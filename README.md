<div class="flex gap-4 overflow-x-auto pb-4 snap-x snap-mandatory">

    @forelse ($offers as $offer)

        <div class="flex-shrink-0 w-64 snap-start
                    rounded-xl border border-gray-200 dark:border-gray-700
                    bg-white dark:bg-gray-900
                    shadow-sm overflow-hidden">

            {{-- Image --}}
            <div class="p-3 pb-0">
                <img
                    src="{{ asset('storage/' . $offer->img) }}"
                    alt="{{ $offer->name }}"
                    class="w-full h-36 object-cover rounded-lg"
                    loading="lazy"
                >
            </div>

            {{-- Content --}}
            <div class="p-4">

                <div class="flex items-center justify-between gap-3">

                    <div class="min-w-0">
                        <h3 class="text-sm font-semibold text-gray-950 dark:text-white truncate">
                            {{ $offer->name }}
                        </h3>

                        <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                            Offer #{{ $offer->id }}
                        </p>
                    </div>

                    <div class="flex-shrink-0">
                        <x-heroicon-o-photo class="w-6 h-6 text-primary-500" />
                    </div>

                </div>

            </div>

        </div>

    @empty

        <div class="w-full rounded-xl border border-gray-200 dark:border-gray-700 p-6 text-center">
            <p class="text-sm text-gray-500">No offers available</p>
        </div>

    @endforelse

</div>