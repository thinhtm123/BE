package com.shop.ticketing.catalog;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Test chạy trên PostgreSQL THẬT dựng bằng Testcontainers, không phải H2.
 * Lý do: H2 không tái hiện được MVCC, CHECK constraint, isolation level —
 * những thứ chính là trọng tâm của dự án này.
 * <p>
 * Yêu cầu: Docker phải đang chạy.
 */
@SpringBootTest
@AutoConfigureMockMvc
@Testcontainers
class EventApiTest {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:17-alpine");

    @Autowired
    MockMvc mockMvc;

    @Test
    void danh_sach_su_kien_tra_ve_du_lieu_seed() throws Exception {
        mockMvc.perform(get("/api/events"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3));
    }

    @Test
    void chi_tiet_su_kien_tra_ve_kem_loai_ve() throws Exception {
        mockMvc.perform(get("/api/events/1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Đêm nhạc Trịnh Công Sơn"))
                .andExpect(jsonPath("$.ticketTypes.length()").value(2));
    }

    @Test
    void khong_tim_thay_su_kien_thi_tra_404() throws Exception {
        mockMvc.perform(get("/api/events/9999"))
                .andExpect(status().isNotFound());
    }

    @Test
    void tao_su_kien_khong_co_loai_ve_thi_tra_400() throws Exception {
        String body = """
                {
                  "name": "Sự kiện thiếu vé",
                  "venue": "Nhà hát Thành phố",
                  "city": "Hồ Chí Minh",
                  "startsAt": "2030-01-01T12:00:00Z",
                  "ticketTypes": []
                }
                """;

        mockMvc.perform(post("/api/events")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors.ticketTypes").exists());
    }
}
