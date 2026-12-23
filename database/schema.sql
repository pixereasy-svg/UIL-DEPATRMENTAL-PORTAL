-- Announcements with no department targeting rows are global.
CREATE TABLE departments (
    department_id INTEGER PRIMARY KEY AUTOINCREMENT,
    code VARCHAR(20) NOT NULL UNIQUE,
    name VARCHAR(150) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE users (
    user_id INTEGER PRIMARY KEY AUTOINCREMENT,
    department_id BIGINT NOT NULL REFERENCES departments(department_id),
    login_identifier VARCHAR(80) NOT NULL UNIQUE,
    email VARCHAR(254) UNIQUE,
    password_hash TEXT NOT NULL,
    role VARCHAR(20) NOT NULL CHECK (role IN ('student', 'staff', 'admin')),
    first_name VARCHAR(80) NOT NULL,
    last_name VARCHAR(80) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE auth_sessions (
    session_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    token_hash TEXT NOT NULL UNIQUE,
    expires_at TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE students (
    user_id BIGINT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    matriculation_number VARCHAR(40) NOT NULL UNIQUE,
    level SMALLINT CHECK (level BETWEEN 1 AND 7),
    admitted_on DATE
);

CREATE TABLE staff (
    user_id BIGINT PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    staff_number VARCHAR(40) NOT NULL UNIQUE,
    job_title VARCHAR(100)
);

CREATE TABLE academic_sessions (
    academic_session_id INTEGER PRIMARY KEY AUTOINCREMENT,
    label VARCHAR(9) NOT NULL UNIQUE,
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    CHECK (ends_on > starts_on)
);

CREATE TABLE academic_terms (
    academic_term_id INTEGER PRIMARY KEY AUTOINCREMENT,
    academic_session_id BIGINT NOT NULL REFERENCES academic_sessions(academic_session_id),
    name VARCHAR(20) NOT NULL CHECK (name IN ('First Semester', 'Second Semester', 'Summer')),
    starts_on DATE NOT NULL,
    ends_on DATE NOT NULL,
    registration_opens_at TIMESTAMPTZ,
    registration_closes_at TIMESTAMPTZ,
    CHECK (ends_on > starts_on),
    CHECK (
        registration_closes_at IS NULL
        OR registration_opens_at IS NULL
        OR registration_closes_at >= registration_opens_at
    ),
    UNIQUE (academic_session_id, name)
);

CREATE TABLE courses (
    course_id INTEGER PRIMARY KEY AUTOINCREMENT,
    department_id BIGINT NOT NULL REFERENCES departments(department_id),
    code VARCHAR(20) NOT NULL,
    title VARCHAR(200) NOT NULL,
    credit_units SMALLINT NOT NULL CHECK (credit_units BETWEEN 1 AND 12),
    description TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (department_id, code)
);

CREATE TABLE grade_scales (
    grade_scale_id INTEGER PRIMARY KEY AUTOINCREMENT,
    department_id BIGINT NOT NULL REFERENCES departments(department_id),
    letter_grade VARCHAR(3) NOT NULL,
    minimum_score NUMERIC(5, 2) NOT NULL CHECK (minimum_score BETWEEN 0 AND 100),
    maximum_score NUMERIC(5, 2) NOT NULL CHECK (maximum_score BETWEEN 0 AND 100),
    grade_point NUMERIC(3, 2) NOT NULL CHECK (grade_point BETWEEN 0 AND 5),
    CHECK (maximum_score >= minimum_score),
    UNIQUE (department_id, letter_grade)
);

CREATE TABLE course_offerings (
    offering_id INTEGER PRIMARY KEY AUTOINCREMENT,
    course_id BIGINT NOT NULL REFERENCES courses(course_id),
    academic_term_id BIGINT NOT NULL REFERENCES academic_terms(academic_term_id),
    lecturer_user_id BIGINT REFERENCES staff(user_id),
    section VARCHAR(20) NOT NULL DEFAULT 'A',
    capacity INTEGER CHECK (capacity IS NULL OR capacity > 0),
    UNIQUE (course_id, academic_term_id, section)
);

CREATE TABLE enrollments (
    enrollment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    student_user_id BIGINT NOT NULL REFERENCES students(user_id),
    offering_id BIGINT NOT NULL REFERENCES course_offerings(offering_id),
    status VARCHAR(20) NOT NULL DEFAULT 'registered'
        CHECK (status IN ('registered', 'completed', 'withdrawn')),
    final_score NUMERIC(5, 2) CHECK (final_score BETWEEN 0 AND 100),
    grade_scale_id BIGINT REFERENCES grade_scales(grade_scale_id),
    registered_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (student_user_id, offering_id),
    UNIQUE (enrollment_id, offering_id),
    CHECK (final_score IS NOT NULL OR grade_scale_id IS NULL)
);

CREATE TABLE assignments (
    assignment_id INTEGER PRIMARY KEY AUTOINCREMENT,
    offering_id BIGINT NOT NULL REFERENCES course_offerings(offering_id) ON DELETE CASCADE,
    created_by BIGINT NOT NULL REFERENCES staff(user_id),
    title VARCHAR(200) NOT NULL,
    description TEXT,
    due_at TIMESTAMPTZ NOT NULL,
    maximum_score NUMERIC(6, 2) CHECK (maximum_score IS NULL OR maximum_score > 0),
    published_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (assignment_id, offering_id)
);

CREATE TABLE assignment_submissions (
    submission_id INTEGER PRIMARY KEY AUTOINCREMENT,
    assignment_id BIGINT NOT NULL,
    offering_id BIGINT NOT NULL,
    student_user_id BIGINT NOT NULL,
    submitted_at TIMESTAMPTZ,
    file_url TEXT,
    answer_text TEXT,
    score NUMERIC(6, 2) CHECK (score IS NULL OR score >= 0),
    feedback TEXT,
    graded_by BIGINT REFERENCES staff(user_id),
    graded_at TIMESTAMPTZ,
    UNIQUE (assignment_id, student_user_id),
    FOREIGN KEY (assignment_id, offering_id)
        REFERENCES assignments(assignment_id, offering_id) ON DELETE CASCADE,
    FOREIGN KEY (student_user_id, offering_id)
        REFERENCES enrollments(student_user_id, offering_id) ON DELETE CASCADE
);

CREATE TABLE course_materials (
    material_id INTEGER PRIMARY KEY AUTOINCREMENT,
    offering_id BIGINT NOT NULL REFERENCES course_offerings(offering_id) ON DELETE CASCADE,
    uploaded_by BIGINT NOT NULL REFERENCES staff(user_id),
    title VARCHAR(200) NOT NULL,
    description TEXT,
    file_url TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE class_meetings (
    meeting_id INTEGER PRIMARY KEY AUTOINCREMENT,
    offering_id BIGINT NOT NULL REFERENCES course_offerings(offering_id) ON DELETE CASCADE,
    day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    starts_at TIME NOT NULL,
    ends_at TIME NOT NULL,
    location VARCHAR(120),
    valid_from DATE,
    valid_until DATE,
    CHECK (ends_at > starts_at),
    CHECK (valid_until IS NULL OR valid_from IS NULL OR valid_until >= valid_from),
    UNIQUE (meeting_id, offering_id)
);

CREATE TABLE attendance_records (
    attendance_id INTEGER PRIMARY KEY AUTOINCREMENT,
    enrollment_id BIGINT NOT NULL,
    offering_id BIGINT NOT NULL,
    meeting_id BIGINT NOT NULL,
    class_date DATE NOT NULL,
    status VARCHAR(12) NOT NULL CHECK (status IN ('present', 'absent', 'late', 'excused')),
    recorded_by BIGINT REFERENCES staff(user_id),
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (enrollment_id, meeting_id, class_date),
    FOREIGN KEY (enrollment_id, offering_id)
        REFERENCES enrollments(enrollment_id, offering_id) ON DELETE CASCADE,
    FOREIGN KEY (meeting_id, offering_id)
        REFERENCES class_meetings(meeting_id, offering_id) ON DELETE CASCADE
);

CREATE TABLE announcements (
    announcement_id INTEGER PRIMARY KEY AUTOINCREMENT,
    author_user_id BIGINT NOT NULL REFERENCES users(user_id),
    category VARCHAR(20) NOT NULL CHECK (category IN ('important', 'academic', 'general')),
    title VARCHAR(240) NOT NULL,
    body TEXT NOT NULL,
    published_at TIMESTAMPTZ,
    expires_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CHECK (expires_at IS NULL OR published_at IS NULL OR expires_at >= published_at)
);

CREATE TABLE announcement_departments (
    announcement_id BIGINT NOT NULL REFERENCES announcements(announcement_id) ON DELETE CASCADE,
    department_id BIGINT NOT NULL REFERENCES departments(department_id) ON DELETE CASCADE,
    PRIMARY KEY (announcement_id, department_id)
);

CREATE TABLE notifications (
    notification_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id BIGINT NOT NULL REFERENCES users(user_id) ON DELETE CASCADE,
    title VARCHAR(200) NOT NULL,
    message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    read_at TIMESTAMPTZ
);

CREATE INDEX idx_users_department_role ON users(department_id, role);
CREATE INDEX idx_auth_sessions_expiry ON auth_sessions(expires_at);
CREATE INDEX idx_offerings_term ON course_offerings(academic_term_id);
CREATE INDEX idx_enrollments_student_status ON enrollments(student_user_id, status);
CREATE INDEX idx_assignments_offering_due ON assignments(offering_id, due_at);
CREATE INDEX idx_submissions_student ON assignment_submissions(student_user_id);
CREATE INDEX idx_attendance_enrollment_date ON attendance_records(enrollment_id, class_date);
CREATE INDEX idx_announcements_published ON announcements(published_at DESC);
CREATE INDEX idx_notifications_unread ON notifications(user_id, created_at DESC)
    WHERE read_at IS NULL;
