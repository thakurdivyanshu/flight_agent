CREATE TABLE people(
    name VARCHAR(50) PRIMARY KEY,
    role VARCHAR(50) NOT NULL CHECK (ROLE IN ('passenger', 'manager'))
);

CREATE TABLE flights (
    id INTEGER PRIMARY KEY,
    number TEXT NOT NULL,
    origin TEXT NOT NULL,
    destination TEXT NOT NULL,
    departs_at TIMESTAMPTZ NOT NULL,
    arrives_at TIMESTAMPTZ NOT NULL,
    fare INTEGER NOT NULL,
    seats_left INTEGER NOT NULL CHECK (seats_left >= 0),
    status TEXT NOT NULL DEFAULT 'scheduled'
    CHECK (status IN (
        'scheduled',
        'delayed',
        'departed',
        'arrived',
        'cancelled'
    ))
);

CREATE TABLE bookings (
    pnr TEXT PRIMARY KEY,
    passenger TEXT NOT NULL REFERENCES people(name),
    flight_id INTEGER NOT NULL REFERENCES flights(id),
    paid INTEGER NOT NULL,
    status TEXT NOT NULL CHECK (
        status IN ('confirmed', 'cancelled', 'refunded')
    ),
    last_key TEXT
);

CREATE TABLE refunds (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pnr TEXT NOT NULL REFERENCES bookings(pnr),
    amount INTEGER NOT NULL CHECK (amount > 0),
    idempotency_key TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE rules (
    rule_id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    description TEXT NOT NULL,
    threshold_amount INTEGER CHECK (threshold_amount > 0)
);

CREATE TABLE runs (
    run_id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
    passenger TEXT NOT NULL REFERENCES people(name),
    status TEXT NOT NULL CHECK (
        status IN (
            'running',
            'waiting_passenger',
            'waiting_manager',
            'completed',
            'failed'
        )
    ),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);


--Db trigger 
CREATE OR REPLACE FUNCTION update_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_runs_updated_at
BEFORE UPDATE ON runs
FOR EACH ROW
EXECUTE FUNCTION update_timestamp();

-- - created_at — Automatically populated during insertion.
-- - updated_at — Automatically populated during insertion and refreshed on every update.
-- - Backend developers don't need to explicitly update the timestamp.
-- - The trigger function can be reused for other tables.


CREATE TABLE waits (
    wait_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    run_id UUID NOT NULL REFERENCES runs(run_id),
    required_role TEXT NOT NULL 
        CHECK (required_role IN ('passenger', 'manager')),
    reason TEXT NOT NULL,
    amount INTEGER CHECK (amount >= 0),
    status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'approved', 'rejected')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    resolved_by TEXT REFERENCES people(name),
    resolved_at TIMESTAMPTZ
);