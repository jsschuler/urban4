Base.@kwdef mutable struct StageModelParams
    stage::Symbol = :farms
    width::Int = 40
    height::Int = 40
    seed::Int = 42

    # 0 means grid center
    market_x::Int = 0
    market_y::Int = 0

    agricultural_rent_adjustment_rate::Float64 = 1.0
    land_use_adjustment_rate::Float64 = 0.3
    distance_metric::Symbol = :manhattan

    household_count::Int = 0
    base_wage::Float64 = 14.0
    reservation_wage_ratio::Float64 = 0.0
    commute_cost_per_block::Float64 = 0.80

    initial_population::Int = 5
    birth_rate::Float64 = 0.05

    commercial_bid_share::Float64 = 0.008
    consumer_access_decay::Float64 = 0.25
    outside_wholesale_cost::Float64 = 1.0
    commercial_access_weight::Float64 = 0.015

    labor_share_of_profit::Float64 = 0.50

    developer_expectation_window::Int = 50
    minimum_build_surplus_ticks::Int = 20

    blender_update_every::Int = 5
end
