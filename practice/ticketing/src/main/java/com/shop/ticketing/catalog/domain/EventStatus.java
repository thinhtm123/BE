package com.shop.ticketing.catalog.domain;

public enum EventStatus {
    /** Mới tạo, chưa bán. */
    DRAFT,
    /** Đang mở bán. */
    ON_SALE,
    /** Ngừng bán (hết vé hoặc admin đóng). */
    CLOSED,
    /** Sự kiện bị huỷ. */
    CANCELLED
}
