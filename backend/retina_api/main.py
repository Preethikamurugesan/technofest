import hashlib
import io
import os
import secrets
import uuid
import base64
import binascii
import time
from datetime import datetime, timedelta, timezone
from enum import StrEnum
from pathlib import Path
from typing import Annotated

import jwt
from fastapi import Depends, FastAPI, File, Form, HTTPException, Request, UploadFile, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, Response
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from PIL import Image, UnidentifiedImageError
from pydantic import BaseModel, Field
from pydantic_settings import BaseSettings, SettingsConfigDict
from pwdlib import PasswordHash
from sqlalchemy import Boolean, DateTime, Float, ForeignKey, Integer, String, Text, create_engine, func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import DeclarativeBase, Mapped, Session, mapped_column, relationship, sessionmaker
from retina_api.services.quality import assess_image_bytes
from retina_api.services.pdf import simple_pdf
from retina_api.integrations.matlab.client import MatlabClient, MatlabUnavailable
from retina_api.integrations.matlab.engine_client import MatlabEngineClient


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")
    database_url: str = "sqlite:///./retina_ai.db"
    jwt_secret: str = "development-only-change-before-deploying"
    jwt_algorithm: str = "HS256"
    access_token_minutes: int = 30
    refresh_token_days: int = 7
    matlab_mode: str = "mock"
    storage_root: str = "./storage"
    cors_origins: str = "http://localhost:5173"
    bootstrap_admin_username: str = "admin"
    bootstrap_admin_password: str = "change-me-before-starting"
    legacy_demo_enabled: bool = False
    rate_limit_per_minute: int = 120
    auto_create_schema: bool = False


settings = Settings()
engine = create_engine(settings.database_url, connect_args={"check_same_thread": False} if settings.database_url.startswith("sqlite") else {})
SessionLocal = sessionmaker(engine, expire_on_commit=False)
password_hash = PasswordHash.recommended()
oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/v1/auth/login")
rate_buckets: dict[str, tuple[float, int]] = {}


class Base(DeclarativeBase): pass


class Role(StrEnum):
    SUPER_ADMIN = "SUPER_ADMIN"; MODEL_ADMIN = "MODEL_ADMIN"; DISTRICT_ADMIN = "DISTRICT_ADMIN"; OPHTHALMOLOGIST = "OPHTHALMOLOGIST"; PHC_OPERATOR = "PHC_OPERATOR"


class ScreeningStatus(StrEnum):
    CREATED="CREATED"; IMAGE_UPLOADED="IMAGE_UPLOADED"; QUALITY_CHECK="QUALITY_CHECK"; IMAGE_ENHANCEMENT="IMAGE_ENHANCEMENT"; AI_PROCESSING="AI_PROCESSING"; PENDING_REVIEW="PENDING_REVIEW"; FINALIZED="FINALIZED"; IMAGE_UNGRADABLE="IMAGE_UNGRADABLE"; CANCELLED="CANCELLED"


class User(Base):
    __tablename__ = "users"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    employee_id: Mapped[str] = mapped_column(String(64), unique=True)
    username: Mapped[str] = mapped_column(String(64), unique=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    role: Mapped[str] = mapped_column(String(32))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
    last_login: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))


class Facility(Base):
    __tablename__ = "facilities"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    facility_code: Mapped[str] = mapped_column(String(64), unique=True)
    name: Mapped[str] = mapped_column(String(160)); district: Mapped[str] = mapped_column(String(100)); state: Mapped[str] = mapped_column(String(100)); facility_type: Mapped[str] = mapped_column(String(64)); active: Mapped[bool] = mapped_column(Boolean, default=True)


class Patient(Base):
    __tablename__ = "patients"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    pseudonymous_patient_id: Mapped[str] = mapped_column(String(80), unique=True)
    age: Mapped[int] = mapped_column(Integer); sex: Mapped[str] = mapped_column(String(16)); diabetes_duration: Mapped[float | None] = mapped_column(Float)
    facility_id: Mapped[str] = mapped_column(ForeignKey("facilities.id")); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class Screening(Base):
    __tablename__ = "screenings"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    screening_id: Mapped[str] = mapped_column(String(64), unique=True)
    patient_id: Mapped[str] = mapped_column(ForeignKey("patients.id")); facility_id: Mapped[str] = mapped_column(ForeignKey("facilities.id")); eye: Mapped[str] = mapped_column(String(8)); status: Mapped[str] = mapped_column(String(32), default=ScreeningStatus.CREATED)
    created_by: Mapped[str] = mapped_column(ForeignKey("users.id")); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now()); updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())


class ImageRecord(Base):
    __tablename__ = "images"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    screening_id: Mapped[str] = mapped_column(ForeignKey("screenings.id")); original_filename: Mapped[str] = mapped_column(String(255)); secure_storage_path: Mapped[str] = mapped_column(String(255)); sha256_hash: Mapped[str] = mapped_column(String(64)); file_size: Mapped[int] = mapped_column(Integer); mime_type: Mapped[str] = mapped_column(String(64)); width: Mapped[int] = mapped_column(Integer); height: Mapped[int] = mapped_column(Integer); image_version: Mapped[int] = mapped_column(Integer, default=1); is_original: Mapped[bool] = mapped_column(Boolean, default=True); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class AnalysisResult(Base):
    __tablename__ = "analysis_results"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    screening_id: Mapped[str] = mapped_column(ForeignKey("screenings.id"), unique=True); model_version: Mapped[str] = mapped_column(String(100)); preprocessing_version: Mapped[str] = mapped_column(String(100)); quality_score: Mapped[float] = mapped_column(Float); quality_status: Mapped[str] = mapped_column(String(32)); dr_grade: Mapped[int | None] = mapped_column(Integer); dr_label: Mapped[str] = mapped_column(String(64)); referable: Mapped[bool] = mapped_column(Boolean); ai_confidence: Mapped[float] = mapped_column(Float); calibrated_confidence: Mapped[float] = mapped_column(Float); processing_time: Mapped[int] = mapped_column(Integer); is_mock: Mapped[bool] = mapped_column(Boolean, default=True); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class Lesion(Base):
    __tablename__ = "lesions"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    screening_id: Mapped[str] = mapped_column(ForeignKey("screenings.id")); lesion_type: Mapped[str] = mapped_column(String(32)); x: Mapped[float] = mapped_column(Float); y: Mapped[float] = mapped_column(Float); width: Mapped[float] = mapped_column(Float); height: Mapped[float] = mapped_column(Float); area: Mapped[float] = mapped_column(Float); confidence: Mapped[float] = mapped_column(Float); mask_path: Mapped[str | None] = mapped_column(String(255)); anatomical_region: Mapped[str | None] = mapped_column(String(80)); model_version: Mapped[str] = mapped_column(String(100)); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class ModelVersion(Base):
    __tablename__ = "model_versions"
    model_id: Mapped[str] = mapped_column(String(80), primary_key=True)
    version: Mapped[str] = mapped_column(String(80), primary_key=True); checksum: Mapped[str] = mapped_column(String(128), unique=True); training_dataset: Mapped[str] = mapped_column(Text); validation_dataset: Mapped[str] = mapped_column(Text); test_dataset: Mapped[str] = mapped_column(Text); training_date: Mapped[datetime] = mapped_column(DateTime(timezone=True)); approval_status: Mapped[str] = mapped_column(String(32)); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class ReportRecord(Base):
    __tablename__ = "reports"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    screening_id: Mapped[str] = mapped_column(ForeignKey("screenings.id"), unique=True); generated_by: Mapped[str] = mapped_column(ForeignKey("users.id")); content_hash: Mapped[str] = mapped_column(String(64)); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class Review(Base):
    __tablename__ = "reviews"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4())); screening_id: Mapped[str] = mapped_column(ForeignKey("screenings.id")); ophthalmologist_id: Mapped[str] = mapped_column(ForeignKey("users.id")); ai_grade: Mapped[int | None] = mapped_column(Integer); final_grade: Mapped[int | None] = mapped_column(Integer); decision: Mapped[str] = mapped_column(String(32)); clinical_comment: Mapped[str | None] = mapped_column(Text); created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class AuditLog(Base):
    __tablename__ = "audit_logs"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4())); user_id: Mapped[str | None] = mapped_column(ForeignKey("users.id")); action: Mapped[str] = mapped_column(String(64)); object_type: Mapped[str] = mapped_column(String(64)); object_id: Mapped[str] = mapped_column(String(64)); old_value: Mapped[str | None] = mapped_column(Text); new_value: Mapped[str | None] = mapped_column(Text); reason: Mapped[str | None] = mapped_column(Text); ip_address: Mapped[str | None] = mapped_column(String(64)); timestamp: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class LoginResponse(BaseModel): access_token: str; refresh_token: str; token_type: str = "bearer"
class CreateScreening(BaseModel):
    pseudonymous_patient_id: str = Field(pattern=r"^[A-Za-z0-9_-]{3,80}$")
    age: int = Field(ge=0, le=125); sex: str = Field(pattern=r"^(MALE|FEMALE|OTHER|UNKNOWN)$"); diabetes_duration: float | None = Field(default=None, ge=0, le=100); eye: str = Field(pattern=r"^(LEFT|RIGHT|BOTH)$"); facility_id: str
class ReviewRequest(BaseModel): decision: str = Field(pattern=r"^(ACCEPT_AI|MODIFY_AI|MARK_UNGRADABLE)$"); final_grade: int | None = Field(default=None, ge=0, le=4); clinical_comment: str | None = Field(default=None, max_length=5000)
class FacilityRequest(BaseModel): facility_code: str = Field(min_length=3, max_length=64); name: str = Field(min_length=2, max_length=160); district: str = Field(min_length=2, max_length=100); state: str = Field(min_length=2, max_length=100); facility_type: str = Field(min_length=2, max_length=64)
class SimulationRequest(BaseModel):
    annual_patients: int = Field(gt=0); working_days: int = Field(gt=0, le=366); patients_per_day: int = Field(gt=0); camera_acquisition_time: float = Field(gt=0); image_size: float = Field(gt=0); network_bandwidth: float = Field(gt=0); upload_latency: float = Field(ge=0); ai_processing_time: float = Field(gt=0); recapture_rate: float = Field(ge=0, le=1); referable_rate: float = Field(ge=0, le=1); doctor_review_time: float = Field(gt=0); number_of_doctors: int = Field(gt=0); number_of_ai_servers: int = Field(gt=0)
class ModelVersionRequest(BaseModel):
    model_id: str = Field(pattern=r"^[A-Za-z0-9_.-]{3,80}$"); version: str = Field(pattern=r"^[A-Za-z0-9_.-]{1,80}$"); checksum: str = Field(pattern=r"^[A-Fa-f0-9]{32,128}$"); training_dataset: str = Field(min_length=1, max_length=5000); validation_dataset: str = Field(min_length=1, max_length=5000); test_dataset: str = Field(min_length=1, max_length=5000); training_date: datetime; approval_status: str = Field(pattern=r"^(DRAFT|VALIDATED|RETIRED)$")


def error(code: str, message: str, http_status: int, details: dict | None = None):
    raise HTTPException(http_status, detail={"error": {"code": code, "message": message, "details": details or {}}})
def db_session():
    with SessionLocal() as db: yield db
DB = Annotated[Session, Depends(db_session)]
def token(subject: str, kind: str, expires: timedelta):
    return jwt.encode({"sub": subject, "typ": kind, "exp": datetime.now(timezone.utc) + expires}, settings.jwt_secret, algorithm=settings.jwt_algorithm)
def audit(db: Session, request: Request, user: User | None, action: str, kind: str, object_id: str, old: str | None = None, new: str | None = None, reason: str | None = None):
    db.add(AuditLog(user_id=user.id if user else None, action=action, object_type=kind, object_id=object_id, old_value=old, new_value=new, reason=reason, ip_address=request.client.host if request.client else None))
def current_user(token_value: Annotated[str, Depends(oauth2_scheme)], db: DB) -> User:
    try: payload = jwt.decode(token_value, settings.jwt_secret, algorithms=[settings.jwt_algorithm])
    except jwt.PyJWTError: error("AUTHENTICATION_FAILED", "Invalid or expired access token.", 401)
    if payload.get("typ") != "access": error("AUTHENTICATION_FAILED", "Invalid access token.", 401)
    user = db.get(User, payload.get("sub"))
    if not user or not user.is_active: error("AUTHENTICATION_FAILED", "User is not active.", 401)
    return user
def require(*roles: Role):
    def guard(user: Annotated[User, Depends(current_user)]):
        if user.role not in roles: error("FORBIDDEN", "You do not have permission for this action.", 403)
        return user
    return guard
def legacy_demo_user(request: Request, db: Session) -> User:
    """Return the local-only legacy UI user; never use this compatibility path in production."""
    if not settings.legacy_demo_enabled or request.headers.get("x-demo-mode") != "true":
        error("AUTHENTICATION_REQUIRED", "Use /api/v1 authentication. Legacy demo mode is disabled.", 401)
    user = db.scalar(select(User).where(User.username == "legacy-demo-operator"))
    if not user:
        user = User(employee_id="DEMO-OPERATOR", username="legacy-demo-operator", password_hash=password_hash.hash(secrets.token_urlsafe(32)), role=Role.PHC_OPERATOR)
        db.add(user); db.commit(); db.refresh(user)
    return user
def legacy_demo_facility(db: Session) -> Facility:
    facility = db.scalar(select(Facility).where(Facility.facility_code == "DEMO-LOCAL"))
    if not facility:
        facility = Facility(facility_code="DEMO-LOCAL", name="Local demonstration facility", district="Demo", state="Demo", facility_type="PHC")
        db.add(facility); db.commit(); db.refresh(facility)
    return facility


app = FastAPI(title="RETINA-AI API", version="1.0.0", docs_url="/api/docs", openapi_url="/api/openapi.json")
app.add_middleware(CORSMiddleware, allow_origins=[x.strip() for x in settings.cors_origins.split(",")], allow_credentials=True, allow_methods=["GET", "POST", "PATCH"], allow_headers=["Authorization", "Content-Type"])
@app.middleware("http")
async def rate_limit(request: Request, call_next):
    key = request.client.host if request.client else "unknown"; now = time.monotonic(); started, count = rate_buckets.get(key, (now, 0))
    if now - started >= 60: started, count = now, 0
    count += 1; rate_buckets[key] = (started, count)
    if count > settings.rate_limit_per_minute: return JSONResponse(status_code=429, content={"error": {"code": "RATE_LIMITED", "message": "Too many requests.", "details": {}}})
    response = await call_next(request); response.headers["X-Content-Type-Options"] = "nosniff"; response.headers["X-Frame-Options"] = "DENY"; return response
@app.exception_handler(HTTPException)
async def http_error(_: Request, exc: HTTPException):
    return JSONResponse(status_code=exc.status_code, content=exc.detail if isinstance(exc.detail, dict) and "error" in exc.detail else {"error": {"code": "HTTP_ERROR", "message": str(exc.detail), "details": {}}})
@app.get("/api/v1/health")
def health(): return {"status": "ok", "matlab_mode": settings.matlab_mode, "clinical_notice": "Clinical decision support only; not a diagnosis."}
@app.on_event("startup")
def startup():
    if settings.auto_create_schema:
        Base.metadata.create_all(engine)
    Path(settings.storage_root, "original").mkdir(parents=True, exist_ok=True)
    with SessionLocal() as db:
        if not db.scalar(select(User).where(User.username == settings.bootstrap_admin_username)):
            db.add(User(employee_id="BOOTSTRAP-ADMIN", username=settings.bootstrap_admin_username, password_hash=password_hash.hash(settings.bootstrap_admin_password), role=Role.SUPER_ADMIN)); db.commit()


@app.post("/api/v1/auth/login", response_model=LoginResponse)
def login(request: Request, form: Annotated[OAuth2PasswordRequestForm, Depends()], db: DB):
    user = db.scalar(select(User).where(User.username == form.username))
    if not user or not password_hash.verify(form.password, user.password_hash): error("AUTHENTICATION_FAILED", "Invalid username or password.", 401)
    if not user.is_active: error("AUTHENTICATION_FAILED", "User is inactive.", 401)
    user.last_login = datetime.now(timezone.utc); audit(db, request, user, "LOGIN", "USER", user.id); db.commit()
    return LoginResponse(access_token=token(user.id, "access", timedelta(minutes=settings.access_token_minutes)), refresh_token=token(user.id, "refresh", timedelta(days=settings.refresh_token_days)))
@app.post("/api/v1/auth/refresh", response_model=LoginResponse)
def refresh(refresh_token: str, db: DB):
    try: claims = jwt.decode(refresh_token, settings.jwt_secret, algorithms=[settings.jwt_algorithm])
    except jwt.PyJWTError: error("AUTHENTICATION_FAILED", "Invalid refresh token.", 401)
    if claims.get("typ") != "refresh" or not db.get(User, claims.get("sub")): error("AUTHENTICATION_FAILED", "Invalid refresh token.", 401)
    return LoginResponse(access_token=token(claims["sub"], "access", timedelta(minutes=settings.access_token_minutes)), refresh_token=token(claims["sub"], "refresh", timedelta(days=settings.refresh_token_days)))
@app.get("/api/v1/auth/me")
def me(user: Annotated[User, Depends(current_user)]): return {"id": user.id, "employee_id": user.employee_id, "username": user.username, "role": user.role}
@app.post("/api/v1/auth/logout", status_code=204)
def logout(request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    # JWTs are short lived; deployment should add a shared token deny-list keyed by jti.
    audit(db, request, user, "LOGOUT", "USER", user.id); db.commit()


@app.post("/api/v1/facilities", status_code=201)
def create_facility(payload: FacilityRequest, db: DB, user: Annotated[User, Depends(require(Role.SUPER_ADMIN, Role.DISTRICT_ADMIN))]):
    row = Facility(**payload.model_dump()); db.add(row)
    try: db.commit()
    except IntegrityError: db.rollback(); error("CONFLICT", "Facility code already exists.", 409)
    return {"id": row.id, "facility_code": row.facility_code, "name": row.name}
@app.get("/api/v1/facilities")
def list_facilities(db: DB, user: Annotated[User, Depends(current_user)]): return [{"id": x.id, "facility_code": x.facility_code, "name": x.name, "district": x.district} for x in db.scalars(select(Facility).where(Facility.active == True))]


@app.post("/api/v1/screenings", status_code=201)
def create_screening(payload: CreateScreening, request: Request, db: DB, user: Annotated[User, Depends(require(Role.PHC_OPERATOR, Role.SUPER_ADMIN, Role.DISTRICT_ADMIN))]):
    if not db.get(Facility, payload.facility_id): error("FACILITY_NOT_FOUND", "Facility was not found.", 404)
    patient = db.scalar(select(Patient).where(Patient.pseudonymous_patient_id == payload.pseudonymous_patient_id))
    if not patient:
        patient = Patient(pseudonymous_patient_id=payload.pseudonymous_patient_id, age=payload.age, sex=payload.sex, diabetes_duration=payload.diabetes_duration, facility_id=payload.facility_id); db.add(patient); db.flush()
    screening = Screening(screening_id=f"SCR-{uuid.uuid4().hex[:12].upper()}", patient_id=patient.id, facility_id=payload.facility_id, eye=payload.eye, created_by=user.id); db.add(screening); db.flush(); audit(db, request, user, "SCREENING_CREATED", "SCREENING", screening.screening_id); db.commit()
    return {"screening_id": screening.screening_id, "status": screening.status, "created_at": screening.created_at}
@app.get("/api/v1/screenings")
def list_screenings(db: DB, user: Annotated[User, Depends(current_user)]):
    return [{"screening_id": x.screening_id, "eye": x.eye, "status": x.status, "created_at": x.created_at} for x in db.scalars(select(Screening).order_by(Screening.created_at.desc()).limit(250))]
@app.get("/api/v1/screenings/{screening_id}")
def get_screening(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    row = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not row: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    audit(db, request, user, "PATIENT_ACCESS", "SCREENING", screening_id); db.commit()
    return {"screening_id": row.screening_id, "eye": row.eye, "status": row.status, "created_at": row.created_at}
@app.post("/api/v1/screenings/{screening_id}/cancel")
def cancel_screening(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(require(Role.PHC_OPERATOR, Role.SUPER_ADMIN))]):
    row = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not row: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    if row.status in (ScreeningStatus.FINALIZED, ScreeningStatus.CANCELLED): error("INVALID_STATE", "This screening cannot be cancelled.", 409)
    row.status = ScreeningStatus.CANCELLED; audit(db, request, user, "SCREENING_CANCELLED", "SCREENING", screening_id); db.commit(); return {"screening_id": screening_id, "status": row.status}


ALLOWED = {"image/jpeg": "JPEG", "image/png": "PNG", "image/tiff": "TIFF"}
@app.post("/api/v1/images/upload/{screening_id}", status_code=201)
async def upload_image(screening_id: str, request: Request, file: Annotated[UploadFile, File()], db: DB, user: Annotated[User, Depends(require(Role.PHC_OPERATOR, Role.SUPER_ADMIN))]):
    screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not screening: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    raw = await file.read()
    if not raw or len(raw) > 25 * 1024 * 1024: error("FILE_TOO_LARGE", "Image must be between 1 byte and 25 MB.", 413)
    try:
        image = Image.open(io.BytesIO(raw)); image.verify(); image = Image.open(io.BytesIO(raw)); actual = image.format
        if actual not in ALLOWED.values(): error("INVALID_IMAGE", "Only JPEG, PNG, and TIFF images are accepted.", 400)
        width, height = image.size
        if not (256 <= width <= 10000 and 256 <= height <= 10000): error("INVALID_DIMENSIONS", "Image dimensions must be 256–10,000 pixels.", 422)
    except UnidentifiedImageError: error("INVALID_IMAGE", "File signature is not a supported image.", 400)
    mime = next(key for key, value in ALLOWED.items() if value == actual); digest = hashlib.sha256(raw).hexdigest(); stored = f"{uuid.uuid4().hex}.{actual.lower()}"; (Path(settings.storage_root) / "original" / stored).write_bytes(raw)
    record = ImageRecord(screening_id=screening.id, original_filename=Path(file.filename or "upload").name, secure_storage_path=f"original/{stored}", sha256_hash=digest, file_size=len(raw), mime_type=mime, width=width, height=height); db.add(record); screening.status = ScreeningStatus.IMAGE_UPLOADED; audit(db, request, user, "IMAGE_UPLOAD", "IMAGE", record.id); db.commit()
    return {"image_id": record.id, "screening_id": screening_id, "sha256": digest, "status": screening.status}


def mock_quality(image: ImageRecord):
    return {"qualityScore": 0.0, "focusScore": 0.0, "illuminationScore": 0.0, "fieldOfViewScore": 0.0, "artifactScore": 0.0, "contrastScore": 0.0, "status": "UNAVAILABLE", "is_mock": True, "note": "MATLAB mock mode deliberately does not produce clinical AI results."}
@app.post("/api/v1/quality/screenings/{screening_id}")
def assess_quality(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(require(Role.PHC_OPERATOR, Role.SUPER_ADMIN))]):
    screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id)); image = db.scalar(select(ImageRecord).join(Screening, ImageRecord.screening_id == Screening.id).where(Screening.screening_id == screening_id, ImageRecord.is_original == True))
    if not screening or not image: error("IMAGE_NOT_FOUND", "Upload an image before quality assessment.", 404)
    try: result = assess_image_bytes((Path(settings.storage_root) / image.secure_storage_path).read_bytes())
    except (OSError, UnidentifiedImageError): error("IMAGE_UNREADABLE", "The stored image could not be safely assessed.", 422)
    screening.status = ScreeningStatus.IMAGE_UNGRADABLE if result["status"] == "UNGRADABLE" else ScreeningStatus.QUALITY_CHECK
    audit(db, request, user, "AI_ANALYSIS", "SCREENING", screening_id, reason="Technical image quality assessment; not a clinical model"); db.commit()
    return result


def require_uploaded_image(screening_id: str, db: Session):
    screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    image = db.scalar(select(ImageRecord).join(Screening, ImageRecord.screening_id == Screening.id).where(Screening.screening_id == screening_id, ImageRecord.is_original == True))
    if not screening or not image: error("IMAGE_NOT_FOUND", "Upload an image before analysis.", 404)
    return screening, image
async def matlab_operation(operation: str, image: ImageRecord) -> dict:
    payload = {"image_path": str((Path(settings.storage_root) / image.secure_storage_path).resolve())}
    try:
        if settings.matlab_mode.lower() == "engine":
            return MatlabEngineClient().run(operation, payload)
        if settings.matlab_mode.lower() == "service":
            return await MatlabClient().run(operation, payload)
    except MatlabUnavailable:
        error("MODEL_UNAVAILABLE", "No validated MATLAB model is connected. Mock mode never generates clinical results.", 503)
    error("MODEL_UNAVAILABLE", "MATLAB_MODE must be engine or service for this operation; mock mode never generates clinical results.", 503)
@app.post("/api/v1/analysis/screenings/{screening_id}/structures")
async def structures(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    _, image = require_uploaded_image(screening_id, db); result = await matlab_operation("structures", image); audit(db, request, user, "AI_ANALYSIS", "SCREENING", screening_id, reason="Validated MATLAB structure analysis"); db.commit(); return result
@app.post("/api/v1/lesions/screenings/{screening_id}/detect")
async def lesions(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    screening, image = require_uploaded_image(screening_id, db); result = await matlab_operation("lesions", image); version = str(result.get("model_version", "validated-matlab-service"))
    for item in result.get("lesions", []):
        db.add(Lesion(screening_id=screening.id, lesion_type=item["type"], x=float(item["x"]), y=float(item["y"]), width=float(item["width"]), height=float(item["height"]), area=float(item["area"]), confidence=float(item["confidence"]), mask_path=None, anatomical_region=item.get("anatomical_region", "retina"), model_version=version))
    audit(db, request, user, "AI_ANALYSIS", "SCREENING", screening_id, reason="Validated MATLAB lesion analysis"); db.commit(); return result
@app.post("/api/v1/analysis/screenings/{screening_id}/grade")
async def grade(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    screening, image = require_uploaded_image(screening_id, db)
    if screening.status == ScreeningStatus.IMAGE_UNGRADABLE: error("IMAGE_UNGRADABLE", "DR prediction is not permitted for an ungradable image.", 409)
    result = await matlab_operation("grade", image); existing = db.scalar(select(AnalysisResult).where(AnalysisResult.screening_id == screening.id))
    values = dict(screening_id=screening.id, model_version=str(result["model_version"]), preprocessing_version=str(result.get("preprocessing_version", "matlab-service")), quality_score=float(result.get("quality_score", 0)), quality_status=str(result.get("quality_status", "MODEL_REPORTED")), dr_grade=int(result["dr_grade"]), dr_label=str(result["dr_label"]), referable=bool(result["referable"]), ai_confidence=float(result["confidence"]), calibrated_confidence=float(result.get("calibrated_confidence", result["confidence"])), processing_time=int(result.get("processing_time_ms", 0)), is_mock=False)
    if existing:
        for key, value in values.items(): setattr(existing, key, value)
    else: db.add(AnalysisResult(**values))
    screening.status = ScreeningStatus.PENDING_REVIEW; audit(db, request, user, "AI_ANALYSIS", "SCREENING", screening_id, reason="Validated MATLAB DR grade"); db.commit(); return result
@app.post("/api/v1/explainability/screenings/{screening_id}")
async def explainability(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    _, image = require_uploaded_image(screening_id, db); result = await matlab_operation("explainability", image); audit(db, request, user, "AI_ANALYSIS", "SCREENING", screening_id, reason="Validated MATLAB explainability output"); db.commit(); return result
@app.get("/api/v1/reports/screenings/{screening_id}")
def report(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not screening: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    analysis = db.scalar(select(AnalysisResult).where(AnalysisResult.screening_id == screening.id)); review_row = db.scalar(select(Review).where(Review.screening_id == screening.id).order_by(Review.created_at.desc()))
    audit(db, request, user, "REPORT_GENERATED", "SCREENING", screening_id); db.commit()
    return {"screening_id": screening_id, "eye": screening.eye, "title": "AI-Assisted Screening Result", "clinical_notice": "Final clinical decision by ophthalmologist.", "ai_result": None if not analysis else {"grade": analysis.dr_grade, "label": analysis.dr_label, "referable": analysis.referable, "confidence": analysis.calibrated_confidence, "model_version": analysis.model_version}, "clinical_review": None if not review_row else {"final_grade": review_row.final_grade, "comment": review_row.clinical_comment, "decision": review_row.decision}}
@app.get("/api/v1/reports/screenings/{screening_id}/pdf")
def report_pdf(screening_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not screening: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    analysis = db.scalar(select(AnalysisResult).where(AnalysisResult.screening_id == screening.id)); review_row = db.scalar(select(Review).where(Review.screening_id == screening.id).order_by(Review.created_at.desc()))
    lines = ["RETINA-AI SCREENING REPORT", "AI-Assisted Screening Result", f"Screening ID: {screening.screening_id}", f"Eye: {screening.eye}", "Clinical Review Required", "Final clinical decision by ophthalmologist."]
    if analysis: lines += [f"AI grade: {analysis.dr_label}", f"Referable DR: {'Yes' if analysis.referable else 'No'}", f"Model version: {analysis.model_version}"]
    else: lines += ["AI assessment: Not available (validated model not connected)"]
    if review_row: lines += [f"Clinical decision: {review_row.decision}", f"Final grade: {review_row.final_grade if review_row.final_grade is not None else 'Not assigned'}", f"Comment: {review_row.clinical_comment or 'None'}"]
    audit(db, request, user, "REPORT_GENERATED", "SCREENING", screening_id, reason="PDF report"); db.commit()
    return Response(simple_pdf(lines), media_type="application/pdf", headers={"Content-Disposition": f'attachment; filename="{screening_id}-report.pdf"', "Cache-Control": "no-store"})
def model_view(row: ModelVersion) -> dict:
    return {"model_id": row.model_id, "version": row.version, "checksum": row.checksum, "training_dataset": row.training_dataset, "validation_dataset": row.validation_dataset, "test_dataset": row.test_dataset, "training_date": row.training_date, "approval_status": row.approval_status, "created_at": row.created_at}
@app.get("/api/v1/models")
def models(db: DB, user: Annotated[User, Depends(require(Role.MODEL_ADMIN, Role.SUPER_ADMIN))]):
    return [model_view(row) for row in db.scalars(select(ModelVersion).order_by(ModelVersion.created_at.desc()))]
@app.post("/api/v1/models", status_code=201)
def create_model(payload: ModelVersionRequest, request: Request, db: DB, user: Annotated[User, Depends(require(Role.MODEL_ADMIN, Role.SUPER_ADMIN))]):
    row = ModelVersion(**payload.model_dump()); db.add(row)
    try: db.flush()
    except IntegrityError: db.rollback(); error("CONFLICT", "Model version or checksum already exists and is immutable.", 409)
    audit(db, request, user, "MODEL_CHANGE", "MODEL_VERSION", f"{row.model_id}:{row.version}", new=row.approval_status, reason="Model version registered"); db.commit(); return model_view(row)
@app.get("/api/v1/models/{model_id}")
def get_model(model_id: str, db: DB, user: Annotated[User, Depends(require(Role.MODEL_ADMIN, Role.SUPER_ADMIN))]):
    rows = list(db.scalars(select(ModelVersion).where(ModelVersion.model_id == model_id).order_by(ModelVersion.created_at.desc())))
    if not rows: error("MODEL_NOT_FOUND", "Model was not found.", 404)
    return [model_view(row) for row in rows]
@app.patch("/api/v1/models/{model_id}/status")
def update_model_status(model_id: str, version: str, approval_status: str, request: Request, db: DB, user: Annotated[User, Depends(require(Role.MODEL_ADMIN, Role.SUPER_ADMIN))]):
    if approval_status not in {"DRAFT", "VALIDATED", "RETIRED"}: error("INVALID_STATUS", "Approval status is invalid.", 422)
    row = db.scalar(select(ModelVersion).where(ModelVersion.model_id == model_id, ModelVersion.version == version))
    if not row: error("MODEL_NOT_FOUND", "Model version was not found.", 404)
    old = row.approval_status; row.approval_status = approval_status; audit(db, request, user, "MODEL_CHANGE", "MODEL_VERSION", f"{model_id}:{version}", old=old, new=approval_status, reason="Approval status changed"); db.commit(); return model_view(row)
@app.post("/api/v1/simulation/run")
def simulation(payload: SimulationRequest, user: Annotated[User, Depends(require(Role.DISTRICT_ADMIN, Role.SUPER_ADMIN))]):
    daily = min(payload.patients_per_day, payload.annual_patients / payload.working_days); processing_capacity = payload.number_of_ai_servers * (86400 / payload.ai_processing_time); review_load = daily * payload.referable_rate * payload.doctor_review_time; review_capacity = payload.number_of_doctors * 8 * 3600; bottleneck = "OPHTHALMOLOGIST_REVIEW" if review_load > review_capacity else "AI_PROCESSING" if daily > processing_capacity else "NONE"
    return {"throughput": daily, "queue_length": max(0, daily - min(processing_capacity, review_capacity / max(payload.doctor_review_time * max(payload.referable_rate, .001), .001))), "waiting_time": 0 if bottleneck == "NONE" else "Simulation adapter estimate required", "processing_utilization": min(1, daily / processing_capacity), "ophthalmologist_utilization": min(1, review_load / review_capacity), "bandwidth_utilization": min(1, daily * payload.image_size / (payload.network_bandwidth * 86400)), "bottleneck": bottleneck, "staffing_recommendation": "No additional staffing indicated by this simplified adapter." if bottleneck == "NONE" else "Validate the Simulink adapter before operational staffing decisions.", "is_mock": True}


@app.post("/api/v1/reviews/screenings/{screening_id}")
def review(screening_id: str, payload: ReviewRequest, request: Request, db: DB, user: Annotated[User, Depends(require(Role.OPHTHALMOLOGIST, Role.SUPER_ADMIN))]):
    screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not screening: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    analysis = db.scalar(select(AnalysisResult).where(AnalysisResult.screening_id == screening.id))
    if payload.decision == "MODIFY_AI" and payload.final_grade is None: error("FINAL_GRADE_REQUIRED", "A final grade is required when modifying AI output.", 422)
    if payload.decision == "MARK_UNGRADABLE" and payload.final_grade is not None: error("INVALID_REVIEW", "Final grade must be null for ungradable images.", 422)
    review_row = Review(screening_id=screening.id, ophthalmologist_id=user.id, ai_grade=analysis.dr_grade if analysis else None, final_grade=payload.final_grade if payload.decision == "MODIFY_AI" else (analysis.dr_grade if analysis else None), decision=payload.decision, clinical_comment=payload.clinical_comment); db.add(review_row); screening.status = ScreeningStatus.FINALIZED if payload.decision != "MARK_UNGRADABLE" else ScreeningStatus.IMAGE_UNGRADABLE; audit(db, request, user, "CLINICAL_OVERRIDE" if payload.decision == "MODIFY_AI" else "CLINICAL_REVIEW", "SCREENING", screening_id, str(analysis.dr_grade) if analysis else None, str(review_row.final_grade), payload.clinical_comment); db.commit(); return {"review_id": review_row.id, "screening_id": screening_id, "status": screening.status, "clinical_notice": "Final clinical decision by ophthalmologist."}


@app.get("/api/v1/dashboard/summary")
def dashboard(db: DB, user: Annotated[User, Depends(current_user)]):
    rows = list(db.scalars(select(Screening)))
    return {"today_screenings": sum(x.created_at.date() == datetime.now(timezone.utc).date() for x in rows), "total_screenings": len(rows), "pending_reviews": sum(x.status == ScreeningStatus.PENDING_REVIEW for x in rows), "referable_cases": db.scalar(select(func.count()).select_from(AnalysisResult).where(AnalysisResult.referable == True)) or 0, "ungradable_images": sum(x.status == ScreeningStatus.IMAGE_UNGRADABLE for x in rows), "average_processing_time": db.scalar(select(func.avg(AnalysisResult.processing_time))) or 0, "current_queue": 0, "network_sync_status": "ONLINE"}
@app.get("/api/v1/dashboard/analytics")
def analytics(db: DB, user: Annotated[User, Depends(require(Role.DISTRICT_ADMIN, Role.SUPER_ADMIN, Role.MODEL_ADMIN))]):
    total = db.scalar(select(func.count()).select_from(Screening)) or 0; ungradable = db.scalar(select(func.count()).select_from(Screening).where(Screening.status == ScreeningStatus.IMAGE_UNGRADABLE)) or 0; referable = db.scalar(select(func.count()).select_from(AnalysisResult).where(AnalysisResult.referable == True)) or 0; pending = db.scalar(select(func.count()).select_from(Screening).where(Screening.status == ScreeningStatus.PENDING_REVIEW)) or 0
    return {"total_screened": total, "referable_percentage": round(100 * referable / total, 2) if total else 0, "ungradable_percentage": round(100 * ungradable / total, 2) if total else 0, "average_processing_time": db.scalar(select(func.avg(AnalysisResult.processing_time))) or 0, "review_workload": pending, "queue_length": pending, "performance_metrics": "Not measured; no validated model evaluation has been recorded."}
@app.get("/api/v1/patients/{pseudonymous_patient_id}")
def patient(pseudonymous_patient_id: str, request: Request, db: DB, user: Annotated[User, Depends(current_user)]):
    row = db.scalar(select(Patient).where(Patient.pseudonymous_patient_id == pseudonymous_patient_id))
    if not row: error("PATIENT_NOT_FOUND", "Patient was not found.", 404)
    audit(db, request, user, "PATIENT_ACCESS", "PATIENT", row.id); db.commit(); return {"pseudonymous_patient_id": row.pseudonymous_patient_id, "age": row.age, "sex": row.sex, "diabetes_duration": row.diabetes_duration, "facility_id": row.facility_id}
@app.get("/api/v1/audit")
def audit_list(db: DB, user: Annotated[User, Depends(require(Role.SUPER_ADMIN, Role.DISTRICT_ADMIN, Role.MODEL_ADMIN))]):
    return [{"action": x.action, "object_type": x.object_type, "object_id": x.object_id, "timestamp": x.timestamp} for x in db.scalars(select(AuditLog).order_by(AuditLog.timestamp.desc()).limit(500))]


# Compatibility routes for the existing React demonstration UI.  These are deliberately
# isolated from the versioned clinical API and only operate with explicit local demo mode.
@app.get("/api/health")
def legacy_health():
    return {"status": "ok", "mode": "LEGACY_DEMO" if settings.legacy_demo_enabled else "OIDC_REQUIRED"}
@app.post("/api/auth/demo")
def legacy_login(request: Request, db: DB):
    user = legacy_demo_user(request, db); audit(db, request, user, "LOGIN", "USER", user.id, reason="Legacy local demonstration"); db.commit()
    return {"subject": user.username, "role": user.role, "demo": True, "is_mock": True}
@app.get("/api/dashboard")
def legacy_dashboard(request: Request, db: DB):
    legacy_demo_user(request, db); rows = list(db.scalars(select(Screening)))
    return {"today": sum(x.created_at.date() == datetime.now(timezone.utc).date() for x in rows), "pendingReviews": sum(x.status == ScreeningStatus.PENDING_REVIEW for x in rows), "referable": 0, "ungradable": sum(x.status == ScreeningStatus.IMAGE_UNGRADABLE for x in rows), "queue": 0, "auditCount": db.scalar(select(func.count()).select_from(AuditLog)) or 0}
@app.post("/api/screenings", status_code=201)
def legacy_create_screening(payload: dict, request: Request, db: DB):
    user = legacy_demo_user(request, db); patient_id = payload.get("patientId")
    if not isinstance(patient_id, str) or not patient_id or len(patient_id) > 80 or not patient_id.replace("-", "").replace("_", "").isalnum(): error("INVALID_REQUEST", "A pseudonymous patient ID is required.", 400)
    facility = legacy_demo_facility(db); patient = db.scalar(select(Patient).where(Patient.pseudonymous_patient_id == patient_id))
    if not patient:
        patient = Patient(pseudonymous_patient_id=patient_id, age=0, sex="UNKNOWN", diabetes_duration=None, facility_id=facility.id); db.add(patient); db.flush()
    eye_map = {"Left": "LEFT", "Right": "RIGHT", "Both": "BOTH"}; screening = Screening(screening_id=f"SCR-{uuid.uuid4().hex[:12].upper()}", patient_id=patient.id, facility_id=facility.id, eye=eye_map.get(payload.get("eye"), "BOTH"), created_by=user.id)
    db.add(screening); db.flush(); audit(db, request, user, "SCREENING_CREATED", "SCREENING", screening.screening_id, reason="Legacy local demonstration"); db.commit()
    return {"id": screening.screening_id, "patientId": patient_id, "eye": payload.get("eye", "Both"), "location": payload.get("location", "Not specified"), "status": screening.status, "createdAt": screening.created_at, "is_mock": True}
@app.post("/api/screenings/{screening_id}/process")
def legacy_process_screening(screening_id: str, payload: dict, request: Request, db: DB):
    user = legacy_demo_user(request, db); screening = db.scalar(select(Screening).where(Screening.screening_id == screening_id))
    if not screening: error("SCREENING_NOT_FOUND", "Screening was not found.", 404)
    data_url = payload.get("image", "")
    if not isinstance(data_url, str) or not data_url.startswith("data:image/") or "," not in data_url: error("INVALID_IMAGE", "A PNG or JPEG data URL is required.", 400)
    try:
        encoded = data_url.split(",", 1)[1]; raw = base64.b64decode(encoded, validate=True); image = Image.open(io.BytesIO(raw)); image.verify()
    except (ValueError, binascii.Error, UnidentifiedImageError): error("INVALID_IMAGE", "Uploaded image could not be validated.", 400)
    if len(raw) > 25 * 1024 * 1024: error("FILE_TOO_LARGE", "Image exceeds the 25 MB limit.", 413)
    screening.status = ScreeningStatus.PENDING_REVIEW
    audit(db, request, user, "AI_ANALYSIS", "SCREENING", screening_id, reason="Legacy demo mock pipeline; no clinical model connected"); db.commit()
    # No grade, confidence, lesion count, or clinical evidence is invented in mock mode.
    return {"id": screening.screening_id, "patientId": db.get(Patient, screening.patient_id).pseudonymous_patient_id, "eye": screening.eye.title(), "status": screening.status, "is_mock": True, "result": {"quality": {"score": 0, "status": "MOCK / NOT ASSESSED"}, "grade": None, "gradeLabel": "Clinical model not connected", "referable": False, "confidence": 0, "lesions": [], "evidence": "Demo pipeline accepted the image. No AI screening result has been generated; clinical review is required.", "gradCamAvailable": False, "modelVersion": "unavailable (MATLAB mock mode)", "is_mock": True}}
