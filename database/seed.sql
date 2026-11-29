BEGIN;

TRUNCATE TABLE
    parcel_events,
    parcels,
    depots,
    customers
RESTART IDENTITY CASCADE;


-- ============================================================
-- CUSTOMERS
-- ============================================================

INSERT INTO customers (
    customer_number,
    name,
    created_at
)
VALUES
    ('100001', 'Adria Webshop d.o.o.', '2026-01-10 09:00:00'),
    ('100002', 'TechStore d.o.o.', '2026-01-12 10:00:00'),
    ('100003', 'Fashion Point d.o.o.', '2026-02-01 08:30:00'),
    ('100004', 'Home Market d.o.o.', '2026-02-15 11:00:00'),
    ('100005', 'Office Supply d.o.o.', '2026-03-01 12:00:00');


-- ============================================================
-- DEPOTS
-- ============================================================

INSERT INTO depots (
    code,
    name
)
VALUES
    ('ZAG', 'Zagreb Depot'),
    ('ST',  'Split Depot'),
    ('RI',  'Rijeka Depot'),
    ('OS',  'Osijek Depot');


-- ============================================================
-- GENERATED PARCELS
-- ============================================================
--
-- Creates 120 parcels distributed across:
--
-- - 5 customers
-- - 4 cities
-- - different pickup dates
-- - COD / non-COD
--
-- Parcel numbers:
--
-- 30000000000001
-- ...
-- 30000000000120
--
-- ============================================================

INSERT INTO parcels (
    parcel_number,
    customer_id,
    receiver_name,
    receiver_country,
    receiver_zip,
    receiver_city,
    cod_amount,
    pickup_date,
    created_at
)
SELECT
    '3000000000' || LPAD(gs::TEXT, 4, '0'),

    ((gs - 1) % 5) + 1,

    'Test Receiver ' || gs,

    'HRV',

    CASE
        WHEN gs % 4 = 0 THEN '10000'
        WHEN gs % 4 = 1 THEN '21000'
        WHEN gs % 4 = 2 THEN '51000'
        ELSE '31000'
    END,

    CASE
        WHEN gs % 4 = 0 THEN 'Zagreb'
        WHEN gs % 4 = 1 THEN 'Split'
        WHEN gs % 4 = 2 THEN 'Rijeka'
        ELSE 'Osijek'
    END,

    CASE
        WHEN gs % 3 = 0
            THEN ROUND((15 + gs * 1.37)::NUMERIC, 2)
        ELSE 0.00
    END,

    DATE '2026-08-01'
        + ((gs - 1) % 10),

    TIMESTAMP '2026-08-01 06:00:00'
        + (gs * INTERVAL '3 minutes')

FROM generate_series(1, 120) AS gs;


-- ============================================================
-- GENERATED PICKED_UP EVENTS
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'PICKED_UP',

    ((p.id - 1) % 4) + 1,

    NULL,
    NULL,

    p.pickup_date::TIMESTAMP
        + TIME '07:30:00',

    p.pickup_date::TIMESTAMP
        + TIME '07:31:00'

FROM parcels p
WHERE p.parcel_number LIKE '300%';


-- ============================================================
-- GENERATED DEPOT_IN EVENTS
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'DEPOT_IN',

    ((p.id - 1) % 4) + 1,

    NULL,
    NULL,

    p.pickup_date::TIMESTAMP
        + TIME '08:15:00',

    p.pickup_date::TIMESTAMP
        + TIME '08:16:00'

FROM parcels p
WHERE p.parcel_number LIKE '300%';


-- ============================================================
-- GENERATED OUT_FOR_DELIVERY EVENTS
-- ============================================================
--
-- Every parcel except every 17th parcel receives an
-- OUT_FOR_DELIVERY event.
--
-- This leaves some parcels in DEPOT_IN status.
--
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'OUT_FOR_DELIVERY',

    ((p.id - 1) % 4) + 1,

    LPAD((((p.id - 1) % 30) + 1)::TEXT, 3, '0'),

    NULL,

    p.pickup_date::TIMESTAMP
        + TIME '09:30:00',

    p.pickup_date::TIMESTAMP
        + TIME '09:31:00'

FROM parcels p
WHERE
    p.parcel_number LIKE '300%'
    AND p.id % 17 <> 0;


-- ============================================================
-- DELIVERED - FIRST ATTEMPT
-- ============================================================
--
-- Roughly half of the generated parcels.
--
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'DELIVERED',

    ((p.id - 1) % 4) + 1,

    LPAD((((p.id - 1) % 30) + 1)::TEXT, 3, '0'),

    NULL,

    p.pickup_date::TIMESTAMP
        + TIME '13:45:00',

    p.pickup_date::TIMESTAMP
        + TIME '13:46:00'

FROM parcels p
WHERE
    p.parcel_number LIKE '300%'
    AND p.id % 6 IN (1, 2, 3)
    AND p.id % 17 <> 0;


-- ============================================================
-- DELIVERY_FAILED
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'DELIVERY_FAILED',

    ((p.id - 1) % 4) + 1,

    LPAD((((p.id - 1) % 30) + 1)::TEXT, 3, '0'),

    CASE
        WHEN p.id % 4 = 0 THEN 'RECIPIENT_NOT_HOME'
        WHEN p.id % 4 = 1 THEN 'ADDRESS_NOT_FOUND'
        WHEN p.id % 4 = 2 THEN 'PHONE_UNREACHABLE'
        ELSE 'REFUSED_BY_RECIPIENT'
    END,

    p.pickup_date::TIMESTAMP
        + TIME '14:15:00',

    p.pickup_date::TIMESTAMP
        + TIME '14:16:00'

FROM parcels p
WHERE
    p.parcel_number LIKE '300%'
    AND p.id % 6 IN (4, 5)
    AND p.id % 17 <> 0;


-- ============================================================
-- RETURNED
-- ============================================================
--
-- Parcels where id % 6 = 5:
--
-- OUT_FOR_DELIVERY
-- DELIVERY_FAILED
-- RETURNED
--
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'RETURNED',

    ((p.id - 1) % 4) + 1,

    NULL,
    NULL,

    p.pickup_date::TIMESTAMP
        + TIME '18:30:00',

    p.pickup_date::TIMESTAMP
        + TIME '18:31:00'

FROM parcels p
WHERE
    p.parcel_number LIKE '300%'
    AND p.id % 6 = 5
    AND p.id % 17 <> 0;


-- ============================================================
-- SECOND DELIVERY ATTEMPTS
-- ============================================================
--
-- Some failed parcels are sent out for delivery again
-- and successfully delivered.
--
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'OUT_FOR_DELIVERY',

    ((p.id - 1) % 4) + 1,

    LPAD((((p.id - 1) % 30) + 31)::TEXT, 3, '0'),

    NULL,

    (p.pickup_date + 1)::TIMESTAMP
        + TIME '08:30:00',

    (p.pickup_date + 1)::TIMESTAMP
        + TIME '08:31:00'

FROM parcels p
WHERE
    p.parcel_number LIKE '300%'
    AND p.id % 12 = 4;


INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    p.id,
    'DELIVERED',

    ((p.id - 1) % 4) + 1,

    LPAD((((p.id - 1) % 30) + 31)::TEXT, 3, '0'),

    NULL,

    (p.pickup_date + 1)::TIMESTAMP
        + TIME '12:45:00',

    (p.pickup_date + 1)::TIMESTAMP
        + TIME '12:46:00'

FROM parcels p
WHERE
    p.parcel_number LIKE '300%'
    AND p.id % 12 = 4;


-- ============================================================
-- SPECIAL / EDGE CASE PARCELS
-- ============================================================

INSERT INTO parcels (
    parcel_number,
    customer_id,
    receiver_name,
    receiver_country,
    receiver_zip,
    receiver_city,
    cod_amount,
    pickup_date,
    created_at
)
VALUES

    (
        '90000000000001',
        1,
        'Ivan Horvat',
        'HRV',
        '10000',
        'Zagreb',
        49.90,
        '2026-08-10',
        '2026-08-10 07:00:00'
    ),

    (
        '90000000000002',
        2,
        'Petra Novak',
        'HRV',
        '21000',
        'Split',
        0.00,
        '2026-08-10',
        '2026-08-10 07:05:00'
    ),

    (
        '90000000000003',
        3,
        'Marko Marić',
        'HRV',
        '51000',
        'Rijeka',
        120.50,
        '2026-08-09',
        '2026-08-09 07:00:00'
    ),

    (
        '90000000000004',
        4,
        'Ana Kovač',
        'HRV',
        '31000',
        'Osijek',
        0.00,
        '2026-08-08',
        '2026-08-08 07:00:00'
    ),

    (
        '90000000000005',
        5,
        'Luka Barić',
        'HRV',
        '10000',
        'Zagreb',
        22.90,
        '2026-08-10',
        '2026-08-10 07:10:00'
    ),

    (
        '90000000000006',
        1,
        'Sara Babić',
        'HRV',
        '21000',
        'Split',
        0.00,
        '2026-08-10',
        '2026-08-10 07:15:00'
    ),

    (
        '90000000000007',
        2,
        'Nikola Jurić',
        'HRV',
        '51000',
        'Rijeka',
        75.00,
        '2026-08-10',
        '2026-08-10 07:20:00'
    ),

    (
        '90000000000008',
        3,
        'Marta Matić',
        'HRV',
        '31000',
        'Osijek',
        0.00,
        '2026-08-10',
        '2026-08-10 07:25:00'
    );


-- ============================================================
-- EDGE CASE 1
--
-- Events were inserted in a different order than they occurred.
--
-- Correct current status:
--
-- DELIVERED
--
-- A solution using MAX(id) instead of event_time will return
-- DELIVERY_FAILED incorrectly.
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    id,
    'PICKED_UP',
    1,
    NULL,
    NULL,
    '2026-08-10 08:00:00',
    '2026-08-10 08:01:00'
FROM parcels
WHERE parcel_number = '90000000000001';


INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    id,
    'OUT_FOR_DELIVERY',
    1,
    '001',
    NULL,
    '2026-08-10 09:00:00',
    '2026-08-10 09:01:00'
FROM parcels
WHERE parcel_number = '90000000000001';


INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    id,
    'DELIVERED',
    1,
    '001',
    NULL,
    '2026-08-10 16:00:00',
    '2026-08-10 16:01:00'
FROM parcels
WHERE parcel_number = '90000000000001';


-- Inserted later, but occurred earlier.
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    id,
    'DELIVERY_FAILED',
    1,
    '001',
    'RECIPIENT_NOT_HOME',
    '2026-08-10 12:00:00',
    '2026-08-10 17:30:00'
FROM parcels
WHERE parcel_number = '90000000000001';


-- ============================================================
-- EDGE CASE 2
--
-- Two delivery attempts.
--
-- Correct current status:
--
-- DELIVERED
--
-- ============================================================

WITH parcel AS (
    SELECT id
    FROM parcels
    WHERE parcel_number = '90000000000002'
)
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT id, event_code, depot_id, tour, reason_code, event_time, created_at
FROM parcel
CROSS JOIN (
    VALUES
        (
            'PICKED_UP',
            2::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 08:00:00',
            TIMESTAMP '2026-08-10 08:01:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            2::BIGINT,
            '101',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 09:00:00',
            TIMESTAMP '2026-08-10 09:01:00'
        ),
        (
            'DELIVERY_FAILED',
            2::BIGINT,
            '101',
            'RECIPIENT_NOT_HOME',
            TIMESTAMP '2026-08-10 12:00:00',
            TIMESTAMP '2026-08-10 12:01:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            2::BIGINT,
            '102',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-11 08:00:00',
            TIMESTAMP '2026-08-11 08:01:00'
        ),
        (
            'DELIVERED',
            2::BIGINT,
            '102',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-11 12:00:00',
            TIMESTAMP '2026-08-11 12:01:00'
        )
) AS e(
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
);


-- ============================================================
-- EDGE CASE 3
--
-- Parcel picked up on 09.08. but delivered on 10.08.
--
-- Useful for date filtering.
--
-- ============================================================

WITH parcel AS (
    SELECT id
    FROM parcels
    WHERE parcel_number = '90000000000003'
)
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT id, event_code, depot_id, tour, reason_code, event_time, created_at
FROM parcel
CROSS JOIN (
    VALUES
        (
            'PICKED_UP',
            3::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-09 08:00:00',
            TIMESTAMP '2026-08-09 08:01:00'
        ),
        (
            'DEPOT_IN',
            3::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-09 18:00:00',
            TIMESTAMP '2026-08-09 18:01:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            3::BIGINT,
            '201',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 09:00:00',
            TIMESTAMP '2026-08-10 09:01:00'
        ),
        (
            'DELIVERED',
            3::BIGINT,
            '201',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 13:00:00',
            TIMESTAMP '2026-08-10 13:01:00'
        )
) AS e(
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
);


-- ============================================================
-- EDGE CASE 4
--
-- Returned parcel.
--
-- ============================================================

WITH parcel AS (
    SELECT id
    FROM parcels
    WHERE parcel_number = '90000000000004'
)
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT id, event_code, depot_id, tour, reason_code, event_time, created_at
FROM parcel
CROSS JOIN (
    VALUES
        (
            'PICKED_UP',
            4::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-08 08:00:00',
            TIMESTAMP '2026-08-08 08:01:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            4::BIGINT,
            '301',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-08 10:00:00',
            TIMESTAMP '2026-08-08 10:01:00'
        ),
        (
            'DELIVERY_FAILED',
            4::BIGINT,
            '301',
            'REFUSED_BY_RECIPIENT',
            TIMESTAMP '2026-08-08 14:00:00',
            TIMESTAMP '2026-08-08 14:01:00'
        ),
        (
            'RETURNED',
            4::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-09 12:00:00',
            TIMESTAMP '2026-08-09 12:01:00'
        )
) AS e(
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
);


-- ============================================================
-- EDGE CASE 5
--
-- Duplicate tracking event.
--
-- Current status is still DELIVERED.
--
-- ============================================================

WITH parcel AS (
    SELECT id
    FROM parcels
    WHERE parcel_number = '90000000000005'
)
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT id, event_code, depot_id, tour, reason_code, event_time, created_at
FROM parcel
CROSS JOIN (
    VALUES
        (
            'PICKED_UP',
            1::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 08:00:00',
            TIMESTAMP '2026-08-10 08:01:00'
        ),
        (
            'DEPOT_IN',
            1::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 09:00:00',
            TIMESTAMP '2026-08-10 09:01:00'
        ),
        (
            'DEPOT_IN',
            1::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 09:00:00',
            TIMESTAMP '2026-08-10 09:02:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            1::BIGINT,
            '010',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 10:00:00',
            TIMESTAMP '2026-08-10 10:01:00'
        ),
        (
            'DELIVERED',
            1::BIGINT,
            '010',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 15:00:00',
            TIMESTAMP '2026-08-10 15:01:00'
        )
) AS e(
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
);


-- ============================================================
-- EDGE CASE 6
--
-- Parcel currently OUT_FOR_DELIVERY.
--
-- ============================================================

WITH parcel AS (
    SELECT id
    FROM parcels
    WHERE parcel_number = '90000000000006'
)
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT id, event_code, depot_id, tour, reason_code, event_time, created_at
FROM parcel
CROSS JOIN (
    VALUES
        (
            'PICKED_UP',
            2::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 08:00:00',
            TIMESTAMP '2026-08-10 08:01:00'
        ),
        (
            'DEPOT_IN',
            2::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 09:00:00',
            TIMESTAMP '2026-08-10 09:01:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            2::BIGINT,
            '110',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 10:00:00',
            TIMESTAMP '2026-08-10 10:01:00'
        )
) AS e(
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
);


-- ============================================================
-- EDGE CASE 7
--
-- Failed delivery with COD.
--
-- ============================================================

WITH parcel AS (
    SELECT id
    FROM parcels
    WHERE parcel_number = '90000000000007'
)
INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT id, event_code, depot_id, tour, reason_code, event_time, created_at
FROM parcel
CROSS JOIN (
    VALUES
        (
            'PICKED_UP',
            3::BIGINT,
            NULL::VARCHAR,
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 08:00:00',
            TIMESTAMP '2026-08-10 08:01:00'
        ),
        (
            'OUT_FOR_DELIVERY',
            3::BIGINT,
            '210',
            NULL::VARCHAR,
            TIMESTAMP '2026-08-10 10:00:00',
            TIMESTAMP '2026-08-10 10:01:00'
        ),
        (
            'DELIVERY_FAILED',
            3::BIGINT,
            '210',
            'ADDRESS_NOT_FOUND',
            TIMESTAMP '2026-08-10 15:00:00',
            TIMESTAMP '2026-08-10 15:01:00'
        )
) AS e(
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
);


-- ============================================================
-- EDGE CASE 8
--
-- Parcel only picked up.
--
-- Useful for testing non-terminal statuses.
--
-- ============================================================

INSERT INTO parcel_events (
    parcel_id,
    event_code,
    depot_id,
    tour,
    reason_code,
    event_time,
    created_at
)
SELECT
    id,
    'PICKED_UP',
    4,
    NULL,
    NULL,
    '2026-08-10 08:00:00',
    '2026-08-10 08:01:00'
FROM parcels
WHERE parcel_number = '90000000000008';


COMMIT;
