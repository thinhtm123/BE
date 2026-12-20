package com.shop.ticketing.catalog.repository;

import com.shop.ticketing.catalog.domain.Event;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface EventRepository extends JpaRepository<Event, Long> {

    /**
     * Lấy chi tiết kèm loại vé bằng MỘT câu truy vấn (left join fetch).
     * Nếu để Hibernate tự lazy-load thì mỗi sự kiện lại thêm 1 query — đúng
     * bài toán N+1 trong PostgreSQL/34_n_plus_one_problem.md.
     */
    @Query("select distinct e from Event e left join fetch e.ticketTypes where e.id = :id")
    Optional<Event> findByIdWithTicketTypes(@Param("id") Long id);

    List<Event> findAllByOrderByStartsAtAsc();

    List<Event> findByCityIgnoreCaseOrderByStartsAtAsc(String city);
}
