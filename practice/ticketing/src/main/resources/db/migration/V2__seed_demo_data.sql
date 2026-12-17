-- V2: Dữ liệu mẫu để có cái mà gọi API ngay. Xoá file này khi làm thật.

INSERT INTO events (name, venue, city, starts_at, status)
VALUES ('Đêm nhạc Trịnh Công Sơn', 'Nhà hát Lớn Hà Nội', 'Hà Nội',
        now() + interval '30 days', 'ON_SALE'),
       ('Liveshow Mỹ Tâm 2027', 'SVĐ Mỹ Đình', 'Hà Nội',
        now() + interval '60 days', 'ON_SALE'),
       ('Hội thảo Backend Việt Nam', 'GEM Center', 'Hồ Chí Minh',
        now() + interval '15 days', 'DRAFT');

INSERT INTO ticket_types (event_id, name, price_vnd, quantity)
VALUES (1, 'Thường', 500000, 300),
       (1, 'VIP', 1500000, 100),
       (2, 'Khán đài A', 800000, 5000),
       (2, 'Sát sân khấu', 3500000, 100),
       (3, 'Vé tham dự', 200000, 200);
