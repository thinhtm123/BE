package com.shop.ticketing.catalog.service;

import com.shop.ticketing.catalog.domain.Event;
import com.shop.ticketing.catalog.domain.TicketType;
import com.shop.ticketing.catalog.dto.CreateEventRequest;
import com.shop.ticketing.catalog.dto.EventDetailResponse;
import com.shop.ticketing.catalog.dto.EventSummaryResponse;
import com.shop.ticketing.catalog.repository.EventRepository;
import com.shop.ticketing.shared.NotFoundException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

@Service
public class EventService {

    private static final Logger log = LoggerFactory.getLogger(EventService.class);

    private final EventRepository eventRepository;

    /** Constructor injection — Spring tự tiêm, không cần @Autowired từ Spring 4.3. */
    public EventService(EventRepository eventRepository) {
        this.eventRepository = eventRepository;
    }

    @Transactional
    public EventDetailResponse create(CreateEventRequest request) {
        Event event = new Event(request.name(), request.venue(), request.city(), request.startsAt());

        request.ticketTypes().forEach(t ->
                event.addTicketType(new TicketType(t.name(), t.priceVnd(), t.quantity())));

        // Quy tắc nghiệp vụ nằm trong aggregate, không nằm ở controller
        event.openForSale();

        Event saved = eventRepository.save(event);
        log.debug("Đã tạo sự kiện id={} với {} loại vé", saved.getId(), saved.getTicketTypes().size());
        return EventDetailResponse.from(saved);
    }

    @Transactional(readOnly = true)
    public List<EventSummaryResponse> list(String city) {
        List<Event> events = (city == null || city.isBlank())
                ? eventRepository.findAllByOrderByStartsAtAsc()
                : eventRepository.findByCityIgnoreCaseOrderByStartsAtAsc(city);

        return events.stream().map(EventSummaryResponse::from).toList();
    }

    @Transactional(readOnly = true)
    public EventDetailResponse detail(Long id) {
        Event event = eventRepository.findByIdWithTicketTypes(id)
                .orElseThrow(() -> NotFoundException.of("sự kiện", id));
        return EventDetailResponse.from(event);
    }
}
