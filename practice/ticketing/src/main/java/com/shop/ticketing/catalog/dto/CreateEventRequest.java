package com.shop.ticketing.catalog.dto;

import java.time.Instant;
import java.util.List;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Future;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

/**
 * Dữ liệu tạo sự kiện mới.
 * <p>
 * {@code @Valid} trên danh sách là bắt buộc — thiếu nó thì Bean Validation chỉ
 * kiểm tra danh sách có rỗng không, chứ không chui vào kiểm tra từng phần tử bên trong.
 */
public record CreateEventRequest(
        @NotBlank @Size(max = 200) String name,
        @NotBlank @Size(max = 200) String venue,
        @NotBlank @Size(max = 100) String city,
        @NotNull @Future(message = "Sự kiện phải diễn ra trong tương lai") Instant startsAt,
        @NotEmpty(message = "Phải có ít nhất một loại vé") @Valid List<CreateTicketTypeRequest> ticketTypes
) {
}
