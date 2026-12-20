-- V1: Khung dữ liệu tối thiểu cho hệ thống bán vé.
-- Nguyên tắc: Flyway là nguồn sự thật của schema, Hibernate chỉ được validate.

CREATE TABLE events (
    id         BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name       VARCHAR(200) NOT NULL,
    venue      VARCHAR(200) NOT NULL,
    city       VARCHAR(100) NOT NULL,
    starts_at  TIMESTAMPTZ  NOT NULL,
    status     VARCHAR(20)  NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE ticket_types (
    id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    event_id  BIGINT       NOT NULL REFERENCES events (id) ON DELETE CASCADE,
    name      VARCHAR(100) NOT NULL,
    price_vnd BIGINT       NOT NULL CHECK (price_vnd >= 0),

    -- quantity là con số sẽ bị 10.000 người tranh nhau ở GĐ1.
    -- CHECK này là chốt chặn CUỐI CÙNG: dù code sai thế nào, DB cũng không cho âm.
    quantity  INT          NOT NULL CHECK (quantity >= 0),

    -- Cột cho optimistic locking (@Version) khi thử cách khoá thứ 3 ở GĐ1.
    version   BIGINT       NOT NULL DEFAULT 0,

    CONSTRAINT uq_ticket_type_name UNIQUE (event_id, name)
);

CREATE TABLE orders (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_code  VARCHAR(32)  NOT NULL UNIQUE,
    buyer_email VARCHAR(200) NOT NULL,
    status      VARCHAR(20)  NOT NULL DEFAULT 'PENDING',
    total_vnd   BIGINT       NOT NULL CHECK (total_vnd >= 0),
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE order_items (
    id             BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id       BIGINT NOT NULL REFERENCES orders (id) ON DELETE CASCADE,
    ticket_type_id BIGINT NOT NULL REFERENCES ticket_types (id),
    quantity       INT    NOT NULL CHECK (quantity > 0),

    -- Chụp lại giá TẠI THỜI ĐIỂM MUA. Không join sang ticket_types để lấy giá,
    -- vì mai admin đổi giá thì hoá đơn cũ phải giữ nguyên giá cũ.
    unit_price_vnd BIGINT NOT NULL CHECK (unit_price_vnd >= 0)
);

CREATE INDEX idx_ticket_types_event ON ticket_types (event_id);
CREATE INDEX idx_order_items_order ON order_items (order_id);
CREATE INDEX idx_events_city_starts ON events (city, starts_at);
