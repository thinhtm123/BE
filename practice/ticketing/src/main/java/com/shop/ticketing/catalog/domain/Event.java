package com.shop.ticketing.catalog.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;

/**
 * Aggregate root của nghiệp vụ catalog: một sự kiện và các loại vé của nó.
 * <p>
 * Không dùng Lombok trong dự án này (1.18.38 chưa chạy được trên JDK 25),
 * nên getter/setter viết tay. Đổi lại không có phép màu nào bị giấu đi.
 */
@Entity
@Table(name = "events")
public class Event {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 200)
    private String name;

    @Column(nullable = false, length = 200)
    private String venue;

    @Column(nullable = false, length = 100)
    private String city;

    @Column(name = "starts_at", nullable = false)
    private Instant startsAt;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private EventStatus status = EventStatus.DRAFT;

    @Column(name = "created_at", insertable = false, updatable = false)
    private Instant createdAt;

    @OneToMany(mappedBy = "event", cascade = CascadeType.ALL, orphanRemoval = true,
            fetch = FetchType.LAZY)
    private List<TicketType> ticketTypes = new ArrayList<>();

    /** JPA bắt buộc phải có constructor rỗng. */
    protected Event() {
    }

    public Event(String name, String venue, String city, Instant startsAt) {
        this.name = name;
        this.venue = venue;
        this.city = city;
        this.startsAt = startsAt;
    }

    /** Luôn thêm loại vé qua đây để hai chiều quan hệ không lệch nhau. */
    public void addTicketType(TicketType ticketType) {
        ticketTypes.add(ticketType);
        ticketType.setEvent(this);
    }

    public void openForSale() {
        if (ticketTypes.isEmpty()) {
            throw new IllegalStateException("Chưa có loại vé nào thì chưa mở bán được");
        }
        this.status = EventStatus.ON_SALE;
    }

    public Long getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getVenue() {
        return venue;
    }

    public void setVenue(String venue) {
        this.venue = venue;
    }

    public String getCity() {
        return city;
    }

    public void setCity(String city) {
        this.city = city;
    }

    public Instant getStartsAt() {
        return startsAt;
    }

    public void setStartsAt(Instant startsAt) {
        this.startsAt = startsAt;
    }

    public EventStatus getStatus() {
        return status;
    }

    public void setStatus(EventStatus status) {
        this.status = status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public List<TicketType> getTicketTypes() {
        return ticketTypes;
    }
}
