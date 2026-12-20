package com.shop.ticketing.catalog.domain;

import com.shop.ticketing.shared.Money;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

/**
 * Một loại vé của sự kiện. {@code quantity} chính là con số sẽ bị tranh chấp ở GĐ1.
 */
@Entity
@Table(name = "ticket_types")
public class TicketType {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "event_id", nullable = false)
    private Event event;

    @Column(nullable = false, length = 100)
    private String name;

    @Column(name = "price_vnd", nullable = false)
    private long priceVnd;

    @Column(nullable = false)
    private int quantity;

    /**
     * Optimistic locking. Hibernate tự tăng cột này mỗi lần UPDATE và thêm
     * {@code WHERE version = ?} — ai ghi sau sẽ nhận OptimisticLockException.
     * Sẽ dùng tới ở GĐ1 khi so sánh 3 cách chống bán lố.
     */
    @Version
    @Column(nullable = false)
    private long version;

    protected TicketType() {
    }

    public TicketType(String name, long priceVnd, int quantity) {
        this.name = name;
        this.priceVnd = priceVnd;
        this.quantity = quantity;
    }

    public Money price() {
        return Money.of(priceVnd);
    }

    public boolean isSoldOut() {
        return quantity <= 0;
    }

    public Long getId() {
        return id;
    }

    public Event getEvent() {
        return event;
    }

    public void setEvent(Event event) {
        this.event = event;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public long getPriceVnd() {
        return priceVnd;
    }

    public void setPriceVnd(long priceVnd) {
        this.priceVnd = priceVnd;
    }

    public int getQuantity() {
        return quantity;
    }

    public void setQuantity(int quantity) {
        this.quantity = quantity;
    }

    public long getVersion() {
        return version;
    }
}
