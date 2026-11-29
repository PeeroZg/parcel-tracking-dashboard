import { db } from '~~/server/utils/database'
import type { ParcelListResponse } from '~~/types/parcel'

const ALLOWED_STATUSES = new Set([
	'PICKED_UP',
	'DEPOT_IN',
	'OUT_FOR_DELIVERY',
	'DELIVERY_FAILED',
	'DELIVERED',
	'RETURNED',
	'NO_EVENTS',
])

const DATE_PATTERN = /^\d{4}-\d{2}-\d{2}$/

export default defineEventHandler(async (event): Promise<ParcelListResponse> => {
	const query = getQuery(event)

	// ------------------------------------------------------------------
	// Parse & validate pagination
	// ------------------------------------------------------------------

	const page = Number.parseInt(String(query.page ?? '1'), 10)
	const limit = Number.parseInt(String(query.limit ?? '20'), 10)

	if (!Number.isInteger(page) || page < 1) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid pagination parameters',
			message: '"page" must be a positive integer',
		})
	}

	if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid pagination parameters',
			message: '"limit" must be an integer between 1 and 100',
		})
	}

	// ------------------------------------------------------------------
	// Parse & validate filters
	// ------------------------------------------------------------------

	const parcelNumber = query.parcelNumber ? String(query.parcelNumber).trim() : null
	const customerId = query.customer ? String(query.customer).trim() : null
	const status = query.status ? String(query.status).trim().toUpperCase() : null
	const dateFrom = query.dateFrom ? String(query.dateFrom).trim() : null
	const dateTo = query.dateTo ? String(query.dateTo).trim() : null

	if (customerId !== null && !/^\d+$/.test(customerId)) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid filter',
			message: '"customer" must be a numeric customer id',
		})
	}

	if (status !== null && !ALLOWED_STATUSES.has(status)) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid filter',
			message: `"status" must be one of: ${[...ALLOWED_STATUSES].join(', ')}`,
		})
	}

	if (dateFrom !== null && (!DATE_PATTERN.test(dateFrom) || Number.isNaN(new Date(dateFrom).getTime()))) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid date range',
			message: '"dateFrom" must be a valid date in YYYY-MM-DD format',
		})
	}

	if (dateTo !== null && (!DATE_PATTERN.test(dateTo) || Number.isNaN(new Date(dateTo).getTime()))) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid date range',
			message: '"dateTo" must be a valid date in YYYY-MM-DD format',
		})
	}

	if (dateFrom !== null && dateTo !== null && dateFrom > dateTo) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Invalid date range',
			message: '"dateFrom" must not be later than "dateTo"',
		})
	}

	// ------------------------------------------------------------------
	// Query
	// ------------------------------------------------------------------
	//
	// The current status of a parcel is the event_code of its parcel_events
	// row with the latest event_time. `DISTINCT ON` picks exactly one row
	// per parcel_id in a single pass over parcel_events, avoiding a
	// per-parcel subquery/lookup.
	//
	// Total count for pagination is computed in the same query via
	// COUNT(*) OVER(), so we only hit the database once per request.

	const offset = (page - 1) * limit

	const sql = `
		WITH latest_events AS (
			SELECT DISTINCT ON (parcel_id)
				parcel_id,
				event_code,
				event_time
			FROM parcel_events
			ORDER BY parcel_id, event_time DESC, id DESC
		),
		filtered AS (
			SELECT
				p.parcel_number,
				c.customer_number,
				c.name AS customer_name,
				p.receiver_name,
				p.receiver_city,
				p.cod_amount,
				p.pickup_date,
				COALESCE(le.event_code, 'NO_EVENTS') AS status
			FROM parcels p
			INNER JOIN customers c ON c.id = p.customer_id
			LEFT JOIN latest_events le ON le.parcel_id = p.id
			WHERE
				($1::text IS NULL OR p.parcel_number ILIKE '%' || $1 || '%')
				AND ($2::bigint IS NULL OR p.customer_id = $2)
				AND ($3::text IS NULL OR COALESCE(le.event_code, 'NO_EVENTS') = $3)
				AND ($4::date IS NULL OR p.pickup_date >= $4)
				AND ($5::date IS NULL OR p.pickup_date <= $5)
		)
		SELECT
			*,
			COUNT(*) OVER() AS total_count
		FROM filtered
		ORDER BY parcel_number ASC
		LIMIT $6 OFFSET $7
	`

	const params = [
		parcelNumber,
		customerId,
		status,
		dateFrom,
		dateTo,
		limit,
		offset,
	]

	try {
		const result = await db.query(sql, params)

		const total = result.rows.length > 0
			? Number.parseInt(result.rows[0].total_count, 10)
			: 0

		return {
			data: result.rows.map((row) => ({
				parcelNumber: row.parcel_number,
				customerNumber: row.customer_number,
				customer: row.customer_name,
				receiverName: row.receiver_name,
				receiverCity: row.receiver_city,
				codAmount: Number(row.cod_amount),
				pickupDate: formatDate(row.pickup_date),
				status: row.status,
			})),
			pagination: {
				page,
				limit,
				total,
				totalPages: Math.max(1, Math.ceil(total / limit)),
			},
		}
	} catch (error) {
		console.error('Failed to fetch parcels:', error)

		throw createError({
			statusCode: 500,
			statusMessage: 'Internal Server Error',
			message: 'Failed to fetch parcels from the database',
		})
	}
})

function formatDate(value: unknown): string {
	if (value instanceof Date) {
		return value.toISOString().slice(0, 10)
	}

	return String(value)
}
