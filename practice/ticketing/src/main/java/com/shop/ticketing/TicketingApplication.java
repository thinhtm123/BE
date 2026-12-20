package com.shop.ticketing;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

import io.swagger.v3.oas.annotations.OpenAPIDefinition;
import io.swagger.v3.oas.annotations.info.Info;

/**
 * Thông tin API khai báo ngay tại đây thay vì tạo thêm một class config riêng —
 * chỉ có đúng 3 dòng thì chưa đáng để đẻ thêm file.
 */
@SpringBootApplication
@OpenAPIDefinition(info = @Info(
        title = "Ticketing API",
        version = "v0.0.1",
        description = "Hệ thống bán vé sự kiện — dự án thực hành Backend"
))
public class TicketingApplication {

    public static void main(String[] args) {
        SpringApplication.run(TicketingApplication.class, args);
    }
}
