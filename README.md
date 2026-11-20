<x-filament-widgets::widget>

    <div
        style="
            display: flex;
            flex-wrap: nowrap;
            gap: 16px;
            overflow-x: auto;
            overflow-y: hidden;
            padding-bottom: 12px;
            scroll-snap-type: x mandatory;
            -webkit-overflow-scrolling: touch;
        "
        dir="ltr"
    >

        @forelse ($offers as $offer)

            <div style="
                flex: 0 0 280px;
                width: 280px;
                scroll-snap-align: start;
            ">

                <x-filament::section>

                    <x-slot name="heading">
                        {{ $offer->name }}
                    </x-slot>

                    <x-slot name="description">
                        Offer #{{ $offer->id }}
                    </x-slot>

                    <img
                        src="{{ asset('storage/' . $offer->img) }}"
                        alt="{{ $offer->name }}"
                        loading="lazy"
                        style="
                            width: 100%;
                            height: 150px;
                            object-fit: cover;
                            border-radius: 8px;
                        "
                    >

                </x-filament::section>

            </div>

        @empty

            <x-filament::section>
                No offers available.
            </x-filament::section>

        @endforelse

    </div>

</x-filament-widgets::widget>