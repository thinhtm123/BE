package com.shop.ticketing.shared;

public class NotFoundException extends RuntimeException {

    public NotFoundException(String message) {
        super(message);
    }

    public static NotFoundException of(String what, Object id) {
        return new NotFoundException("Không tìm thấy %s với id = %s".formatted(what, id));
    }
}
