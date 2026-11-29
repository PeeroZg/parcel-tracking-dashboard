import { db } from '~~/server/utils/database'
import type { ParcelDetail } from '~~/types/parcel'

export default defineEventHandler(async (event): Promise<ParcelDetail> => {
	const parcelNumber = getRouterParam(event, 'parcelNumber')

	if (!parcelNumber || !/^\d+$/.test(parcelNumber)) {
		throw createError({
			statusCode: 400,
			statusMessage: 'Bad Request',
			message: 'Invalid parcel number',
		})
	}

	// ------------------------------------------------------------------
	// Parcel + customer details
	// ------------------------------------------------------------------

	let parcelRow

	try {
		const result = await db.query(
			`
				SELECT
					p.id,
					p.parcel_number,
					p.receiver_name,
					p.receiver_country,
					p.receiver_zip,
					p.receiver_city,
					p.cod_amount,
					p.pickup_date,
					c.customer_number,
					c.name AS customer_name
				FROM parcels p
				INNER JOIN customers c ON c.id = p.customer_id
				WHERE p.parcel_number = $1
			`,
			[parcelNumber],
		)

		parcelRow = result.rows[0]
	} catch (error) {
		console.error('Failed to fetch parcel:', error)

		throw createError({
			statusCode: 500,
			statusMessage: 'Internal Server Error',
			message: 'Failed to fetch parcel from the database',
		})
	}

	if (!parcelRow) {
		throw createError({
			statusCode: 404,
			statusMessage: 'Not Found',
			message: `Parcel "${parcelNumber}" was not found`,
		})
	}

	// ------------------------------------------------------------------
	// Full tracking history, chronologically ordered by event_time
	// ------------------------------------------------------------------

	let eventRows

	try {
		const result = await db.query(
			`
				SELECT
					e.event_code,
					e.event_time,
					d.code AS depot_code,
					e.tour,
					e.reason_code
				FROM parcel_events e
				LEFT JOIN depots d ON d.id = e.depot_id
				WHERE e.parcel_id = $1
				ORDER BY e.event_time ASC, e.id ASC
			`,
			[parcelRow.id],
		)

		eventRows = result.rows
	} catch (error) {
		console.error('Failed to fetch parcel events:', error)

		throw createError({
			statusCode: 500,
			statusMessage: 'Internal Server Error',
			message: 'Failed to fetch tracking history from the database',
		})
	}

	const currentStatus = eventRows.length > 0
		? eventRows[eventRows.length - 1].event_code
		: 'NO_EVENTS'

	return {
		parcelNumber: parcelRow.parcel_number,
		customer: {
			customerNumber: parcelRow.customer_number,
			name: parcelRow.customer_name,
		},
		receiver: {
			name: parcelRow.receiver_name,
			country: parcelRow.receiver_country,
			zip: parcelRow.receiver_zip,
			city: parcelRow.receiver_city,
		},
		codAmount: Number(parcelRow.cod_amount),
		pickupDate: formatDate(parcelRow.pickup_date),
		currentStatus,
		events: eventRows.map((row) => ({
			eventCode: row.event_code,
			eventTime: new Date(row.event_time).toISOString(),
			depot: row.depot_code ?? null,
			tour: row.tour ?? null,
			reasonCode: row.reason_code ?? null,
		})),
	}
})

function formatDate(value: unknown): string {
	if (value instanceof Date) {
		return value.toISOString().slice(0, 10)
	}

	return String(value)
}
