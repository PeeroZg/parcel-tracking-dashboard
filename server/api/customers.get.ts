import { db } from '~~/server/utils/database'
import type { CustomerOption } from '~~/types/parcel'

export default defineEventHandler(async (): Promise<CustomerOption[]> => {
	try {
		const result = await db.query(
			`
				SELECT id, customer_number, name
				FROM customers
				ORDER BY name ASC
			`,
		)

		return result.rows.map((row) => ({
			id: row.id,
			customerNumber: row.customer_number,
			name: row.name,
		}))
	} catch (error) {
		console.error('Failed to fetch customers:', error)

		throw createError({
			statusCode: 500,
			statusMessage: 'Internal Server Error',
			message: 'Failed to fetch customers from the database',
		})
	}
})
