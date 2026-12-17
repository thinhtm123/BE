package com.shop.ticketing.catalog.dto;

import com.shop.ticketing.catalog.domain.TicketType;
import com.shop.ticketing.shared.Money;

/**
 * Một loại vé trả về cho client.
 * <p>
 * Trả cả {@code priceVnd} (số, để client tự tính) lẫn {@code priceText}
 * (đã format sẵn "1.500.000 ₫") — tránh mỗi client lại tự format một kiểu.
 */
public record TicketTypeResponse(
        Long id, String name, long priceVnd, String priceText,
        int quantity, boolean soldOut
) {
    public static TicketTypeResponse from(TicketType t) {
        return new TicketTypeResponse(t.getId(), t.getName(), t.getPriceVnd(),
                Money.of(t.getPriceVnd()).format(), t.getQuantity(), t.isSoldOut());
    }
}
