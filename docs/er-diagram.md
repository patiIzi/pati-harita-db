# Pati İzi — E-R Diyagramı

`README.md` ve `docs/schema-contract.md` doğrultusunda 5 modüldeki 23 tablonun ilişkileri:

```mermaid
erDiagram
    roles ||--o{ users : "role_id"
    users ||--o{ addresses : "user_id"
    districts ||--o{ addresses : "district_id"

    species ||--o{ breeds : "species_id"
    users ||--o{ pets : "owner_id"
    breeds ||--o{ pets : "breed_id"
    pets ||--o{ vaccinations : "pet_id"
    pets ||--o{ health_records : "pet_id"

    users ||--o{ providers : "user_id"
    addresses ||--o{ providers : "address_id"
    providers ||--o{ services : "provider_id"
    providers ||--o{ availability : "provider_id"
    users ||--o{ bookings : "user_id"
    pets ||--o{ bookings : "pet_id"
    services ||--o{ bookings : "service_id"

    users ||--o{ posts : "user_id"
    posts ||--o{ comments : "post_id"
    users ||--o{ comments : "user_id"
    comments ||--o{ comments : "parent_comment_id"
    users ||--o{ likes : "user_id"
    posts ||--o{ likes : "post_id"
    comments ||--o{ likes : "comment_id"

    users ||--o{ events : "organizer_id"
    events ||--o{ event_participants : "event_id"
    users ||--o{ event_participants : "user_id"

    bookings ||--o| reviews : "booking_id (UNIQUE)"
    providers ||--o{ reviews : "provider_id"
    users ||--o{ reviews : "reviewer_id"

    product_categories ||--o{ products : "category_id"
    users ||--o{ orders : "user_id"
    orders ||--o{ order_items : "order_id"
    products ||--o{ order_items : "product_id"
```
