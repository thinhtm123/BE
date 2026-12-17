package com.shop.ticketing.shared;

import java.text.NumberFormat;
import java.util.Locale;

/**
 * Value Object cho tiền Việt.
 * <p>
 * Lưu bằng {@code long} đơn vị đồng, không dùng BigDecimal: VNĐ không có phần lẻ,
 * và số nguyên thì không bao giờ dính lỗi scale khi cộng trừ.
 * <p>
 * Là {@code record} nên bất biến (immutable) và có sẵn equals/hashCode đúng.
 */
public record Money(long vnd) {

    public static final Money ZERO = new Money(0);

    public Money {
        if (vnd < 0) {
            throw new IllegalArgumentException("Số tiền không được âm: " + vnd);
        }
    }

    public static Money of(long vnd) {
        return new Money(vnd);
    }

    public Money plus(Money other) {
        return new Money(this.vnd + other.vnd);
    }

    public Money times(int quantity) {
        if (quantity < 0) {
            throw new IllegalArgumentException("Số lượng không được âm: " + quantity);
        }
        return new Money(this.vnd * quantity);
    }

    /** Ví dụ: 1.500.000 ₫ */
    public String format() {
        return NumberFormat.getCurrencyInstance(Locale.of("vi", "VN")).format(vnd);
    }
}
