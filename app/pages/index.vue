<script setup lang="ts">
import type { CustomerOption, ParcelListResponse, ParcelStatus } from '~~/types/parcel'

const STATUS_OPTIONS: { label: string, value: ParcelStatus | 'NO_EVENTS' | 'ALL' }[] = [
	{ label: 'All statuses', value: 'ALL' },
	{ label: 'Picked up', value: 'PICKED_UP' },
	{ label: 'Depot in', value: 'DEPOT_IN' },
	{ label: 'Out for delivery', value: 'OUT_FOR_DELIVERY' },
	{ label: 'Delivery failed', value: 'DELIVERY_FAILED' },
	{ label: 'Delivered', value: 'DELIVERED' },
	{ label: 'Returned', value: 'RETURNED' },
]

// Filters (bound to form inputs)
const parcelNumber = ref('')
const customer = ref('ALL')
const status = ref<ParcelStatus | 'NO_EVENTS' | 'ALL'>('ALL')
const dateFrom = ref('')
const dateTo = ref('')

// Applied filters (only updated when "Search" is pressed) + pagination
const page = ref(1)
const limit = ref(20)

const appliedQuery = ref({
	parcelNumber: '',
	customer: 'ALL',
	status: 'ALL',
	dateFrom: '',
	dateTo: '',
})

function applyFilters() {
	appliedQuery.value = {
		parcelNumber: parcelNumber.value.trim(),
		customer: customer.value,
		status: status.value,
		dateFrom: dateFrom.value,
		dateTo: dateTo.value,
	}
	page.value = 1
}

function resetFilters() {
	parcelNumber.value = ''
	customer.value = 'ALL'
	status.value = 'ALL'
	dateFrom.value = ''
	dateTo.value = ''
	applyFilters()
}

const queryParams = computed(() => ({
	...(appliedQuery.value.parcelNumber ? { parcelNumber: appliedQuery.value.parcelNumber } : {}),
	...(appliedQuery.value.customer !== 'ALL' ? { customer: appliedQuery.value.customer } : {}),
	...(appliedQuery.value.status !== 'ALL' ? { status: appliedQuery.value.status } : {}),
	...(appliedQuery.value.dateFrom ? { dateFrom: appliedQuery.value.dateFrom } : {}),
	...(appliedQuery.value.dateTo ? { dateTo: appliedQuery.value.dateTo } : {}),
	page: page.value,
	limit: limit.value,
}))

const { data, status: fetchStatus, error, refresh } = await useFetch<ParcelListResponse>(
	'/api/parcels',
	{ query: queryParams, watch: [queryParams] },
)

const { data: customers } = await useFetch<CustomerOption[]>('/api/customers')

function goToPage(newPage: number) {
	if (!data.value) return
	if (newPage < 1 || newPage > data.value.pagination.totalPages) return
	page.value = newPage
}

function statusColor(value: string) {
	switch (value) {
		case 'DELIVERED':
			return 'success'
		case 'DELIVERY_FAILED':
		case 'RETURNED':
			return 'error'
		case 'OUT_FOR_DELIVERY':
			return 'warning'
		default:
			return 'neutral'
	}
}

const currency = new Intl.NumberFormat('hr-HR', { style: 'currency', currency: 'EUR' })
</script>

<template>
	<div class="mx-auto max-w-6xl p-6 space-y-6">
		<h1 class="text-2xl font-bold">
			Parcel Tracking Dashboard
		</h1>

		<!-- Filters -->
		<form
			class="grid grid-cols-1 gap-4 rounded-lg border border-gray-200 p-4 dark:border-gray-800 sm:grid-cols-2 lg:grid-cols-5"
			@submit.prevent="applyFilters"
		>
			<UFormField label="Parcel number">
				<UInput v-model="parcelNumber" placeholder="e.g. 30000000000001" class="w-full" />
			</UFormField>

			<UFormField label="Customer">
				<USelect
					v-model="customer"
					class="w-full"
					:items="[{ label: 'All customers', value: 'ALL' }, ...(customers ?? []).map(c => ({ label: c.name, value: String(c.id) }))]"
				/>
			</UFormField>

			<UFormField label="Status">
				<USelect v-model="status" class="w-full" :items="STATUS_OPTIONS" />
			</UFormField>

			<UFormField label="Pickup date from">
				<UInput v-model="dateFrom" type="date" class="w-full" />
			</UFormField>

			<UFormField label="Pickup date to">
				<UInput v-model="dateTo" type="date" class="w-full" />
			</UFormField>

			<div class="flex items-end gap-2 lg:col-span-5">
				<UButton type="submit" label="Search" icon="i-lucide-search" />
				<UButton type="button" color="neutral" variant="soft" label="Reset" @click="resetFilters" />
			</div>
		</form>

		<!-- Error state -->
		<UAlert
			v-if="error"
			color="error"
			variant="subtle"
			title="Failed to load parcels"
			:description="(error?.data as any)?.message || error?.message"
		/>

		<!-- Loading state -->
<div v-else-if="fetchStatus === 'pending'" class="space-y-2">
	<USkeleton v-for="i in 6" :key="i" class="h-10 w-full" />
</div>

		<!-- Empty state -->
		<div v-else-if="!data?.data.length" class="py-12 text-center text-gray-500">
			No parcels found for the selected filters.
		</div>

		<!-- Results -->
		<div v-else class="space-y-4">
			<div class="overflow-x-auto rounded-lg border border-gray-200 dark:border-gray-800">
				<table class="w-full text-sm">
					<thead class="bg-gray-50 text-left dark:bg-gray-900">
						<tr>
							<th class="p-3">Parcel number</th>
							<th class="p-3">Customer</th>
							<th class="p-3">Receiver</th>
							<th class="p-3">City</th>
							<th class="p-3 text-right">COD</th>
							<th class="p-3">Status</th>
							<th class="p-3">Pickup date</th>
						</tr>
					</thead>
					<tbody>
						<tr
							v-for="parcel in data.data"
							:key="parcel.parcelNumber"
							class="cursor-pointer border-t border-gray-200 hover:bg-gray-50 dark:border-gray-800 dark:hover:bg-gray-900"
							@click="navigateTo(`/parcels/${parcel.parcelNumber}`)"
						>
							<td class="p-3 font-mono">{{ parcel.parcelNumber }}</td>
							<td class="p-3">{{ parcel.customer }}</td>
							<td class="p-3">{{ parcel.receiverName }}</td>
							<td class="p-3">{{ parcel.receiverCity }}</td>
							<td class="p-3 text-right">{{ currency.format(parcel.codAmount) }}</td>
							<td class="p-3">
								<UBadge :color="statusColor(parcel.status)" variant="subtle">
									{{ parcel.status }}
								</UBadge>
							</td>
							<td class="p-3">{{ parcel.pickupDate }}</td>
						</tr>
					</tbody>
				</table>
			</div>

			<!-- Pagination -->
			<div class="flex items-center justify-between">
				<p class="text-sm text-gray-500">
					Page {{ data.pagination.page }} of {{ data.pagination.totalPages }}
					({{ data.pagination.total }} parcels)
				</p>
				<div class="flex gap-2">
					<UButton
						label="Previous"
						variant="soft"
						color="neutral"
						:disabled="data.pagination.page <= 1"
						@click="goToPage(data.pagination.page - 1)"
					/>
					<UButton
						label="Next"
						variant="soft"
						color="neutral"
						:disabled="data.pagination.page >= data.pagination.totalPages"
						@click="goToPage(data.pagination.page + 1)"
					/>
				</div>
			</div>
		</div>
	</div>
</template>
