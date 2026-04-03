CREATE ROLE replicator WITH REPLICATION LOGIN PASSWORD 'replpass';

CREATE TABLE IF NOT EXISTS events (
    id BIGSERIAL PRIMARY KEY,
    message TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

INSERT INTO events (message) VALUES ('primary started');