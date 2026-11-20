
<x-filament-widgets::widget>

    <div
        dir="ltr"
        style="
            display: flex;
            gap: 18px;
            overflow-x: auto;
            padding: 5px 3px 18px;
            scroll-snap-type: x mandatory;
        "
    >

        @forelse ($offers as $offer)

            <div style="
                flex: 0 0 300px;
                min-width: 300px;
                scroll-snap-align: start;
            ">

                <x-filament::section
                    class="h-full"
                >

                    <div style="position: relative;">

                        <img
                            src="{{ asset('storage/' . $offer->img) }}"
                            alt="{{ $offer->name }}"
                            loading="lazy"
                            style="
                                width: 100%;
                                height: 175px;
                                object-fit: cover;
                                border-radius: 12px;
                                display: block;
                            "
                        >

                        <div style="
                            position: absolute;
                            top: 10px;
                            left: 10px;
                            background: rgba(0, 0, 0, .65);
                            color: white;
                            padding: 5px 10px;
                            border-radius: 7px;
                            font-size: 11px;
                            font-weight: 600;
                            backdrop-filter: blur(8px);
                        ">
                            OFFER #{{ $offer->id }}
                        </div>

                    </div>

                    <div style="
                        display: flex;
                        align-items: center;
                        justify-content: space-between;
                        gap: 12px;
                        margin-top: 15px;
                    ">

                        <div style="min-width: 0;">

                            <div style="
                                font-size: 14px;
                                font-weight: 650;
                                overflow: hidden;
                                text-overflow: ellipsis;
                                white-space: nowrap;
                            ">
                                {{ $offer->name }}
                            </div>

                            <div style="
                                font-size: 11px;
                                color: #929292;
                                margin-top: 4px;
                            ">
                                Slider campaign
                            </div>

                        </div>

                        <div style="
                            width: 38px;
                            height: 38px;
                            flex-shrink: 0;
                            border-radius: 11px;
                            display: flex;
                            align-items: center;
                            justify-content: center;
                            color: #009999;
                            background: rgba(0, 153, 153, .12);
                        ">
                            <x-heroicon-o-photo style="width: 20px; height: 20px;" />
                        </div>

                    </div>

                </x-filament::section>

            </div>

        @empty

            <x-filament::section>
                No offers available.
            </x-filament::section>

        @endforelse

    </div>

</x-filament-widgets::widget>
