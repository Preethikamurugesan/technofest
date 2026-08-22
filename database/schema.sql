-- Retinal telemedicine persistence schema.
-- PostgreSQL-compatible SQL; enable foreign-key enforcement in the target database.

CREATE TABLE IF NOT EXISTS FACILITIES (
    facility_id UUID PRIMARY KEY,
    facility_code VARCHAR(64) NOT NULL UNIQUE,
    name VARCHAR(255) NOT NULL,
    district VARCHAR(128),
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS USERS (
    user_id UUID PRIMARY KEY,
    employee_id VARCHAR(128) NOT NULL UNIQUE,
    display_name VARCHAR(255) NOT NULL,
    role VARCHAR(64) NOT NULL CHECK (role IN ('SUPER_ADMIN', 'MODEL_ADMIN', 'DISTRICT_ADMIN', 'OPHTHALMOLOGIST', 'PHC_OPERATOR')),
    facility_id UUID REFERENCES FACILITIES(facility_id),
    mfa_required BOOLEAN NOT NULL DEFAULT TRUE,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS PATIENTS (
    patient_id UUID PRIMARY KEY,
    pseudonymous_id VARCHAR(128) NOT NULL UNIQUE,
    facility_id UUID NOT NULL REFERENCES FACILITIES(facility_id),
    birth_year SMALLINT,
    sex VARCHAR(32),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (birth_year IS NULL OR birth_year BETWEEN 1900 AND 2100)
);

CREATE TABLE IF NOT EXISTS SCREENINGS (
    screening_id UUID PRIMARY KEY,
    screening_code VARCHAR(128) NOT NULL UNIQUE,
    patient_id UUID NOT NULL REFERENCES PATIENTS(patient_id),
    facility_id UUID NOT NULL REFERENCES FACILITIES(facility_id),
    eye VARCHAR(16) NOT NULL,
    diabetes_duration_years NUMERIC(5,2),
    screening_location VARCHAR(255),
    status VARCHAR(32) NOT NULL DEFAULT 'CREATED',
    created_by UUID NOT NULL REFERENCES USERS(user_id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (eye IN ('LEFT', 'RIGHT', 'BOTH'))
);

CREATE TABLE IF NOT EXISTS IMAGES (
    image_id UUID PRIMARY KEY,
    screening_id UUID NOT NULL REFERENCES SCREENINGS(screening_id),
    eye VARCHAR(16) NOT NULL,
    object_uri TEXT NOT NULL,
    content_sha256 CHAR(64) NOT NULL,
    quality_score NUMERIC(5,2),
    quality_status VARCHAR(16),
    captured_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (screening_id, eye, content_sha256)
);

CREATE TABLE IF NOT EXISTS MODEL_VERSIONS (
    model_version_id UUID PRIMARY KEY,
    model_name VARCHAR(128) NOT NULL,
    model_version VARCHAR(128) NOT NULL,
    preprocessing_version VARCHAR(128) NOT NULL,
    artifact_sha256 CHAR(64) NOT NULL,
    training_dataset TEXT NOT NULL,
    validation_dataset TEXT NOT NULL,
    test_dataset TEXT NOT NULL,
    training_date TIMESTAMPTZ NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'VALIDATION',
    approval_status VARCHAR(32) NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (model_name, model_version, preprocessing_version),
    UNIQUE (artifact_sha256),
    CHECK (approval_status IN ('DRAFT', 'VALIDATION', 'VALIDATED', 'RETIRED'))
);

CREATE TABLE IF NOT EXISTS MODEL_DEPLOYMENTS (
    deployment_id UUID PRIMARY KEY,
    model_version_id UUID NOT NULL REFERENCES MODEL_VERSIONS(model_version_id),
    previous_model_version_id UUID REFERENCES MODEL_VERSIONS(model_version_id),
    action VARCHAR(32) NOT NULL CHECK (action IN ('ACTIVATED', 'ROLLBACK')),
    actor_user_id UUID NOT NULL REFERENCES USERS(user_id),
    reason TEXT NOT NULL,
    deployed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS AI_PREDICTIONS (
    prediction_id UUID PRIMARY KEY,
    screening_id UUID NOT NULL REFERENCES SCREENINGS(screening_id),
    image_id UUID NOT NULL REFERENCES IMAGES(image_id),
    model_version_id UUID NOT NULL REFERENCES MODEL_VERSIONS(model_version_id),
    model_version VARCHAR(128) NOT NULL,
    preprocessing_version VARCHAR(128) NOT NULL,
    predicted_at TIMESTAMPTZ NOT NULL,
    confidence NUMERIC(7,6) NOT NULL,
    ai_grade SMALLINT,
    quality_score NUMERIC(5,2) NOT NULL,
    referable_dr BOOLEAN,
    result_json JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (confidence BETWEEN 0 AND 1),
    CHECK (quality_score BETWEEN 0 AND 100),
    CHECK (ai_grade IS NULL OR ai_grade BETWEEN 0 AND 4)
);

CREATE TABLE IF NOT EXISTS LESIONS (
    lesion_id UUID PRIMARY KEY,
    prediction_id UUID NOT NULL REFERENCES AI_PREDICTIONS(prediction_id),
    lesion_type VARCHAR(64) NOT NULL,
    location_x NUMERIC(10,3),
    location_y NUMERIC(10,3),
    width NUMERIC(10,3),
    height NUMERIC(10,3),
    area NUMERIC(14,3),
    confidence NUMERIC(7,6),
    mask_uri TEXT,
    anatomical_region VARCHAR(128),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 1)
);

CREATE TABLE IF NOT EXISTS REVIEWS (
    review_id UUID PRIMARY KEY,
    screening_id UUID NOT NULL REFERENCES SCREENINGS(screening_id),
    prediction_id UUID NOT NULL REFERENCES AI_PREDICTIONS(prediction_id),
    reviewer_id UUID NOT NULL REFERENCES USERS(user_id),
    decision VARCHAR(32) NOT NULL,
    final_grade SMALLINT,
    clinical_comment TEXT,
    reviewed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (decision IN ('AI ACCEPT', 'AI MODIFY', 'IMAGE UNGRADABLE', 'CLINICAL OVERRIDE')),
    CHECK (final_grade IS NULL OR final_grade BETWEEN 0 AND 4)
);

CREATE TABLE IF NOT EXISTS REPORTS (
    report_id UUID PRIMARY KEY,
    screening_id UUID NOT NULL REFERENCES SCREENINGS(screening_id),
    prediction_id UUID NOT NULL REFERENCES AI_PREDICTIONS(prediction_id),
    review_id UUID REFERENCES REVIEWS(review_id),
    report_json JSONB NOT NULL,
    generated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS AUDIT_LOGS (
    audit_id UUID PRIMARY KEY,
    actor_user_id UUID REFERENCES USERS(user_id),
    screening_id UUID REFERENCES SCREENINGS(screening_id),
    who VARCHAR(255) NOT NULL,
    what VARCHAR(255) NOT NULL,
    event_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    where_context VARCHAR(255) NOT NULL,
    action VARCHAR(64) NOT NULL,
    object_type VARCHAR(128) NOT NULL,
    old_value TEXT,
    new_value TEXT,
    reason TEXT NOT NULL,
    details_json JSONB NOT NULL
);

-- Historical prediction rows are append-only. Updates/deletes require an explicit
-- controlled migration process outside the application service account.
REVOKE UPDATE, DELETE ON AI_PREDICTIONS FROM PUBLIC;
REVOKE UPDATE, DELETE ON AUDIT_LOGS FROM PUBLIC;
CREATE INDEX IF NOT EXISTS idx_predictions_screening ON AI_PREDICTIONS(screening_id, predicted_at);
CREATE INDEX IF NOT EXISTS idx_audit_screening_time ON AUDIT_LOGS(screening_id, event_at);
