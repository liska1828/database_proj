
DROP TABLE IF EXISTS seat_allocations CASCADE;
DROP TABLE IF EXISTS invitations CASCADE;
DROP TABLE IF EXISTS subscription_seat_changes CASCADE;
DROP TABLE IF EXISTS subscription_periods CASCADE;
DROP TABLE IF EXISTS subscriptions CASCADE;
DROP TABLE IF EXISTS plan_versions CASCADE;
DROP TABLE IF EXISTS plans CASCADE;
DROP TABLE IF EXISTS employees CASCADE;
DROP TABLE IF EXISTS account_managers CASCADE;
DROP TABLE IF EXISTS organizations CASCADE;


CREATE TABLE organizations (
    organization_id SERIAL PRIMARY KEY,
    name TEXT NOT NULL,
    domain TEXT NOT NULL UNIQUE,
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'suspended', 'closed')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);


CREATE TABLE account_managers (
    manager_id SERIAL PRIMARY KEY,
    full_name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);


CREATE TABLE employees (
    employee_id SERIAL PRIMARY KEY,
    organization_id INTEGER NOT NULL REFERENCES organizations(organization_id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    email TEXT NOT NULL UNIQUE,
    org_role TEXT NOT NULL DEFAULT 'member'
        CHECK (org_role IN ('org_admin', 'member')),
    membership_status TEXT NOT NULL DEFAULT 'active'
        CHECK (membership_status IN ('active', 'suspended', 'removed')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    removed_at TIMESTAMPTZ,
    UNIQUE (employee_id, organization_id),
    CHECK (removed_at IS NULL OR removed_at >= joined_at)
);

CREATE TABLE plans (
    plan_id SERIAL PRIMARY KEY,
    code TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL UNIQUE,
    description TEXT
);


CREATE TABLE plan_versions (
    plan_version_id SERIAL PRIMARY KEY,
    plan_id integer NOT NULL REFERENCES plans(plan_id) ON DELETE RESTRICT,
    version_number integer NOT NULL CHECK (version_number > 0),
    price_per_seat_usd NUMERIC(10, 2) NOT NULL CHECK (price_per_seat_usd >= 0),
    min_seats integer NOT NULL DEFAULT 1 CHECK (min_seats >= 1),
    max_seats integer CHECK (max_seats IS NULL OR max_seats >= min_seats),
    effective_from TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    is_current BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_plan_version UNIQUE (plan_id, version_number)
);


CREATE TABLE subscriptions (
    subscription_id SERIAL PRIMARY KEY,
    organization_id integer NOT NULL REFERENCES organizations(organization_id) ON DELETE RESTRICT,
    plan_version_id integer NOT NULL REFERENCES plan_versions(plan_version_id) ON DELETE RESTRICT,
    account_manager_id integer NOT NULL REFERENCES account_managers(manager_id) ON DELETE RESTRICT,
    current_seat_limit integer NOT NULL CHECK (current_seat_limit > 0),
    status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'expired', 'canceled')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT uq_subscription_org UNIQUE (subscription_id, organization_id)
);


CREATE UNIQUE INDEX uq_one_active_subscription_per_org
    ON subscriptions (organization_id)
    WHERE status = 'active';


CREATE TABLE subscription_periods (
    period_id SERIAL PRIMARY KEY,
    subscription_id integer NOT NULL REFERENCES subscriptions(subscription_id) ON DELETE RESTRICT,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    seats_paid integer NOT NULL CHECK (seats_paid > 0),
    payment_confirmed BOOLEAN NOT NULL DEFAULT FALSE,
    payment_confirmation_ref TEXT UNIQUE,
    CONSTRAINT chk_period_dates CHECK (ends_at > starts_at),
    CONSTRAINT chk_payment_ref_required CHECK (
        (payment_confirmed = TRUE AND payment_confirmation_ref IS NOT NULL) OR
        (payment_confirmed = FALSE)
    )
);

CREATE TABLE subscription_seat_changes (
    change_id SERIAL PRIMARY KEY,
    subscription_id integer NOT NULL REFERENCES subscriptions(subscription_id) ON DELETE RESTRICT,
    changed_by_manager_id integer NOT NULL REFERENCES account_managers(manager_id),
    previous_seats integer NOT NULL CHECK (previous_seats >= 0),
    new_seats integer NOT NULL CHECK (new_seats > 0),
    change_type TEXT NOT NULL
        CHECK (change_type IN ('initial', 'upgrade', 'downgrade')),
    effective_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reason TEXT
);


CREATE TABLE invitations (
    invitation_id SERIAL PRIMARY KEY,
    organization_id integer NOT NULL,
    invited_email TEXT NOT NULL,
    invited_by_employee_id integer NOT NULL,
    idempotency_key TEXT NOT NULL UNIQUE,
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'accepted', 'expired', 'revoked')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ,
    CONSTRAINT fk_inv_admin_org
        FOREIGN KEY (invited_by_employee_id, organization_id)
        REFERENCES employees(employee_id, organization_id)
);


CREATE TABLE seat_allocations (
    allocation_id SERIAL PRIMARY KEY,
    subscription_id integer NOT NULL,
    employee_id integer NOT NULL,
    organization_id integer NOT NULL,
    assigned_by_employee_id integer NOT NULL,
    allocated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    released_at TIMESTAMPTZ,
    release_reason TEXT
        CHECK (release_reason IS NULL OR release_reason IN (
            'manual_release', 'member_removed', 'downgrade_rebalance', 'subscription_expired'
        )),

    CONSTRAINT fk_alloc_sub_org
        FOREIGN KEY (subscription_id, organization_id)
        REFERENCES subscriptions(subscription_id, organization_id),
    CONSTRAINT fk_alloc_emp_org
        FOREIGN KEY (employee_id, organization_id)
        REFERENCES employees(employee_id, organization_id),
    CONSTRAINT fk_alloc_admin_org
        FOREIGN KEY (assigned_by_employee_id, organization_id)
        REFERENCES employees(employee_id, organization_id),
    CONSTRAINT chk_alloc_dates
        CHECK (released_at IS NULL OR released_at >= allocated_at)
);


CREATE UNIQUE INDEX uq_one_active_seat_per_employee
    ON seat_allocations (subscription_id, employee_id)
    WHERE released_at IS NULL;
