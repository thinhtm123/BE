package com.shop.ticketing.catalog.dto;

import java.time.Instant;
import java.util.List;

import com.shop.ticketing.catalog.domain.Event;
import com.shop.ticketing.catalog.domain.EventStatus;

/**
 * Sự kiện đầy đủ kèm các loại vé, dùng cho màn hình chi tiết.
 * <p>
 * Hàm {@code from()} đọc {@code getTicketTypes()} nên BẮT BUỘC phải được gọi khi
 * transaction còn mở và entity đã được nạp bằng {@code left join fetch} —
 * nếu không sẽ dính LazyInitializationException. Đó là lý do việc nắn DTO nằm
 * trong EventService chứ không phải ở Controller.
 */
public record EventDetailResponse(
        Long id, String name, String venue, String city,
        Instant startsAt, EventStatus status,
        List<TicketTypeResponse> ticketTypes
) {
    public static EventDetailResponse from(Event e) {
        return new EventDetailResponse(e.getId(), e.getName(), e.getVenue(),
                e.getCity(), e.getStartsAt(), e.getStatus(),
                e.getTicketTypes().stream().map(TicketTypeResponse::from).toList());
    }
}
