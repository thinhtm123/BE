package com.shop.ticketing.shared;

import jakarta.servlet.http.HttpServletRequest;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Gom lỗi về một chỗ, trả về theo chuẩn RFC 7807 (ProblemDetail có sẵn từ Spring 6).
 * <p>
 * Nguyên tắc chia mức log — hay bị làm ngược:
 * <ul>
 *   <li><b>Lỗi do client (4xx)</b>: KHÔNG log mức error. Gõ sai id sản phẩm là
 *       chuyện thường ngày, không phải sự cố. Log error cho mấy cái này là tự
 *       làm ngập hệ thống cảnh báo rồi tập cho cả đội thói quen phớt lờ nó.</li>
 *   <li><b>Lỗi không lường trước (5xx)</b>: log mức error KÈM stack trace, vì
 *       đây mới là thứ cần người xem. Nhưng stack trace chỉ nằm trong log,
 *       tuyệt đối không trả ra cho client
 *       (security/11_api_security_checklist_output.md).</li>
 * </ul>
 */
@RestControllerAdvice
public class ApiExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(ApiExceptionHandler.class);

    @ExceptionHandler(NotFoundException.class)
    public ProblemDetail onNotFound(NotFoundException ex) {
        log.debug("Không tìm thấy tài nguyên: {}", ex.getMessage());
        return ProblemDetail.forStatusAndDetail(HttpStatus.NOT_FOUND, ex.getMessage());
    }

    @ExceptionHandler(IllegalStateException.class)
    public ProblemDetail onIllegalState(IllegalStateException ex) {
        log.debug("Vi phạm quy tắc nghiệp vụ: {}", ex.getMessage());
        return ProblemDetail.forStatusAndDetail(HttpStatus.CONFLICT, ex.getMessage());
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ProblemDetail onIllegalArgument(IllegalArgumentException ex) {
        log.debug("Tham số không hợp lệ: {}", ex.getMessage());
        return ProblemDetail.forStatusAndDetail(HttpStatus.BAD_REQUEST, ex.getMessage());
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ProblemDetail onValidationFailed(MethodArgumentNotValidException ex) {
        Map<String, String> fieldErrors = new LinkedHashMap<>();
        ex.getBindingResult().getFieldErrors()
                .forEach(err -> fieldErrors.put(err.getField(), err.getDefaultMessage()));

        log.debug("Dữ liệu không hợp lệ: {}", fieldErrors);

        ProblemDetail problem = ProblemDetail.forStatusAndDetail(
                HttpStatus.BAD_REQUEST, "Dữ liệu gửi lên không hợp lệ");
        problem.setProperty("errors", fieldErrors);
        return problem;
    }

    /**
     * Lưới an toàn cuối cùng. Không có nó thì Spring trả về trang lỗi mặc định,
     * và tuỳ cấu hình có thể lộ cả tên class, tên bảng, câu SQL ra ngoài.
     */
    @ExceptionHandler(Exception.class)
    public ProblemDetail onUnexpected(Exception ex, HttpServletRequest request) {
        // requestId đã nằm sẵn trong MDC nhờ RequestLoggingFilter, nên dòng log này
        // và dòng truy cập của cùng request sẽ khớp mã với nhau.
        log.error("Lỗi không lường trước khi xử lý {} {}", request.getMethod(),
                request.getRequestURI(), ex);

        return ProblemDetail.forStatusAndDetail(HttpStatus.INTERNAL_SERVER_ERROR,
                "Hệ thống gặp sự cố. Vui lòng thử lại sau.");
    }
}
