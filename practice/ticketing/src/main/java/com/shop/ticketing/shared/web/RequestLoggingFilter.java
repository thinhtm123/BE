package com.shop.ticketing.shared.web;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.UUID;

/**
 * Gắn một mã định danh cho mỗi request rồi ghi một dòng log khi request kết thúc.
 * <p>
 * Vì sao cần: khi 200 request chạy đồng thời, log của chúng trộn lẫn vào nhau.
 * Có {@code requestId} thì lọc ra được toàn bộ dấu vết của đúng một request.
 * Tới GĐ4 (Kafka) và GĐ8 (nhiều service) thì mã này sẽ được truyền qua header
 * để lần vết xuyên suốt cả hệ thống.
 * <p>
 * Cố ý KHÔNG ghi body và header của request — xem
 * security/11_api_security_checklist_output.md: body chứa mật khẩu, header chứa
 * token. Log lộ ra là coi như mất. Đó cũng là lý do không dùng
 * {@code CommonsRequestLoggingFilter} của Spring, vì nó log cả payload.
 */
@Component
@Order(Ordered.HIGHEST_PRECEDENCE + 10)
public class RequestLoggingFilter extends OncePerRequestFilter {

    private static final Logger log = LoggerFactory.getLogger(RequestLoggingFilter.class);

    private static final String HEADER = "X-Request-Id";
    private static final String MDC_KEY = "requestId";
    private static final int MAX_ID_LENGTH = 64;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response,
                                    FilterChain chain) throws ServletException, IOException {

        MDC.put(MDC_KEY, resolveRequestId(request));
        response.setHeader(HEADER, MDC.get(MDC_KEY));

        long startedAt = System.nanoTime();
        try {
            chain.doFilter(request, response);
        } finally {
            long elapsedMs = (System.nanoTime() - startedAt) / 1_000_000;

            // Chỉ method + đường dẫn + mã trạng thái + thời gian. Không query string
            // (dễ lẫn dữ liệu cá nhân), không body, không header.
            log.info("{} {} -> {} ({} ms)", request.getMethod(), request.getRequestURI(),
                    response.getStatus(), elapsedMs);

            // BẮT BUỘC dọn MDC. Thread (nhất là virtual thread trong pool) được tái sử dụng,
            // quên dọn là request sau mang nhầm requestId của request trước.
            MDC.remove(MDC_KEY);
        }
    }

    /**
     * Ưu tiên mã do phía gọi gửi sang (để nối dấu vết liên service), không có thì tự sinh.
     * Cắt ngắn và lọc ký tự lạ vì đây là dữ liệu từ bên ngoài — chống log injection
     * (kẻ tấn công nhét ký tự xuống dòng để giả mạo dòng log).
     */
    private String resolveRequestId(HttpServletRequest request) {
        String incoming = request.getHeader(HEADER);
        if (incoming == null || incoming.isBlank()) {
            return UUID.randomUUID().toString().substring(0, 8);
        }
        String cleaned = incoming.replaceAll("[^A-Za-z0-9._-]", "");
        if (cleaned.isBlank()) {
            return UUID.randomUUID().toString().substring(0, 8);
        }
        return cleaned.length() > MAX_ID_LENGTH ? cleaned.substring(0, MAX_ID_LENGTH) : cleaned;
    }

    /** Không log các lượt thăm dò sức khoẻ, nếu không log sẽ ngập rác. */
    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        return request.getRequestURI().startsWith("/actuator");
    }
}
