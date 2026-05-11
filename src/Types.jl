struct CropType
    name::Symbol
    yield_per_lot::Float64
    market_price::Float64
    transport_cost_per_unit_distance::Float64
    production_cost_per_lot::Float64
end

struct CentralMarket
    id::Int
    x::Int
    y::Int
    output_prices::Dict{Symbol, Float64}
end

mutable struct Farm
    id::Int
    lot_id::Int
    crop_type::Symbol
    output::Float64
    revenue::Float64
    transport_cost::Float64
    production_cost::Float64
    land_rent_paid::Float64
    surplus::Float64
end

mutable struct Lot
    id::Int
    x::Int
    y::Int
    land_use::Symbol   # :empty, :farm, :central_market, :residential, :commercial, :road
    crop_type::Union{Symbol, Nothing}
    distance_to_market::Float64
    land_rent::Float64
    farm_surplus::Float64
    residential_rent::Float64   # bid surface, positive everywhere within frontier
    consumer_access::Float64    # normalized gravitational access to residential lots (mean≈1)
    commercial_rent::Float64    # commercial bid rent
    employment_bonus::Float64   # net wage bonus from nearest shop (Stage 4+; 0 if unemployed)
    shop_wage::Float64          # wage a shop at this lot can offer (for commercial lots)
    occupant_id::Union{Int, Nothing}
end

mutable struct TickMetrics
    tick::Int
    # Agricultural (all stages)
    farm_count::Int
    occupied_farm_lots::Int
    mean_land_rent::Float64
    max_land_rent::Float64
    mean_farm_surplus::Float64
    total_agricultural_output::Float64
    total_agricultural_transport_cost::Float64
    land_rent_distance_correlation::Float64
    land_rent_distance_slope::Float64
    # Residential (Stage 2+)
    population::Int
    housed_households::Int
    mean_residential_rent::Float64
    residential_rent_distance_slope::Float64
    residential_rent_distance_correlation::Float64
    residential_radius::Float64
    # Commercial (Stage 3+)
    shop_count::Int
    mean_commercial_rent::Float64
    commercial_rent_distance_slope::Float64
    commercial_rent_distance_correlation::Float64
    consumer_access_distance_slope::Float64
    # Employment (Stage 4+)
    employment_rate::Float64
    mean_shop_wage::Float64
    mean_household_income::Float64
end

mutable struct ModelState
    params::StageModelParams
    tick::Int
    population::Int
    lots::Vector{Lot}
    market::CentralMarket
    farms::Dict{Int, Farm}   # lot_id => Farm
    crop_types::Vector{CropType}
    metrics_history::Vector{TickMetrics}
end
