package com.shop.ticketing.catalog.dto;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/** Một loại vé trong yêu cầu tạo sự kiện. */
public record CreateTicketTypeRequest(
        @NotBlank @Size(max = 100) String name,
        @Min(value = 0, message = "Giá vé không được âm") long priceVnd,
        @Min(value = 1, message = "Số lượng vé phải lớn hơn 0") int quantity
) {
}
