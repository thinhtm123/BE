package com.shop.ticketing.catalog.web;

import com.shop.ticketing.catalog.dto.CreateEventRequest;
import com.shop.ticketing.catalog.dto.EventDetailResponse;
import com.shop.ticketing.catalog.dto.EventSummaryResponse;
import com.shop.ticketing.catalog.service.EventService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/events")
public class EventController {

    private final EventService eventService;

    public EventController(EventService eventService) {
        this.eventService = eventService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public EventDetailResponse create(@Valid @RequestBody CreateEventRequest request) {
        return eventService.create(request);
    }

    @GetMapping
    public List<EventSummaryResponse> list(@RequestParam(required = false) String city) {
        return eventService.list(city);
    }

    @GetMapping("/{id}")
    public EventDetailResponse detail(@PathVariable Long id) {
        return eventService.detail(id);
    }
}
