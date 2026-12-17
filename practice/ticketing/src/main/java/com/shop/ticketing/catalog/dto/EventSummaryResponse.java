package com.shop.ticketing.catalog.dto;

import java.time.Instant;

import com.shop.ticketing.catalog.domain.Event;
import com.shop.ticketing.catalog.domain.EventStatus;

/**
 * Sự kiện ở dạng rút gọn, dùng cho màn hình danh sách.
 * <p>
 * Cố ý KHÔNG có loại vé: nhờ vậy truy vấn danh sách không chạm tới quan hệ
 * {@code LAZY}, nên Hibernate chỉ chạy đúng một câu SELECT trên bảng events.
 * Hình dạng DTO quyết định luôn số câu SQL.
 */
public record EventSummaryResponse(
        Long id, String name, String venue, String city,
        Instant startsAt, EventStatus status
) {
    public static EventSummaryResponse from(Event e) {
        return new EventSummaryResponse(e.getId(), e.getName(), e.getVenue(),
                e.getCity(), e.getStartsAt(), e.getStatus());
    }
}
