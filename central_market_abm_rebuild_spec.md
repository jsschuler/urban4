# Central-Market ABM Rebuild Specification

## Purpose

This document instructs the coding assistant to refactor the current urban ABM into a staged central-market model that can reproduce stable commercial and residential rent gradients without relying on fragile cold-start dynamics.

The current project has accumulated multiple stabilizing mechanisms — outside labor, outside input supply, lease renewal, cash-flow gates, tiered I-O networks, and developer rent triggers — but the recurring failure modes suggest that the model is trying to bootstrap too many endogenous markets at once. The rebuild should start from a simpler spatial economy with an analytically interpretable rent gradient and then add urban complexity in controlled layers.

The first target is a farming community surrounding a central market. Farms should produce agricultural output, ship it to the central market, and bid for land based on net surplus after transport costs. This creates a stable von Thünen-style land-rent gradient before residential, commercial, labor, and I-O markets are reintroduced.

The existing Blender interface should be preserved. The model should also retain a web interface for running simulations, inspecting metrics, and visualizing spatial outcomes.

---

## High-Level Design Principle

Separate the model into stages. Each stage must be able to run and produce a stable equilibrium-like spatial pattern before the next stage is enabled.

The staged sequence is:

1. **Stage 0: Central market + farms only**
2. **Stage 1: Multiple crops and agricultural land-use rings**
3. **Stage 2: Residential households with exogenous central-market employment**
4. **Stage 3: Simple commercial shops using outside wholesale supply**
5. **Stage 4: Endogenous shop employment**
6. **Stage 5: Slow residential and commercial developers**
7. **Stage 6: Optional I-O linkages**

The coding assistant should not try to preserve all existing firm, lease, cash-flow, and I-O machinery in the initial rebuild. Those mechanisms can remain in the repository, but the new model path should be modular and should run independently of the older full urban economy.

---

## Non-Negotiable Requirements

### Preserve the Blender Interface

The existing Blender interface must remain available. Do not remove or break the current pipeline used to export simulation state to Blender.

Add support for the new central-market/farming model in the existing Blender export layer.

Minimum Blender export fields per lot:

- `lot_id`
- `x`
- `y`
- `distance_to_market`
- `land_use`
- `crop_type`
- `land_rent`
- `farm_surplus`
- `occupant_id`
- `residential_rent`, if residential stage is active
- `commercial_rent`, if commercial stage is active
- `road_access`, if roads are active

### Farm Coloring in Blender

Farms should be colored **straw** by default.

Suggested color:

```text
farm_color = RGB(0.86, 0.74, 0.45)
hex = #DBC070
```

Use the straw color for generic farms. Later crop-specific colors can be layered on top, but the first implementation should make farm land visually distinct from residential and commercial land.

Suggested land-use colors:

| Land Use | Color Name | Hex |
|---|---:|---:|
| Empty / undeveloped | muted gray-green | `#6F7F6A` |
| Farm | straw | `#DBC070` |
| Central market | dark brick / market red | `#8B2F2F` |
| Residential | blue | `#4A78A8` |
| Commercial | purple | `#7A4FA3` |
| Road | dark gray | `#343434` |

The Blender renderer should be able to distinguish land-use mode from rent-gradient mode.

Required Blender visualization modes:

1. `land_use`
2. `land_rent_gradient`
3. `farm_surplus`
4. `residential_rent_gradient`, when available
5. `commercial_rent_gradient`, when available

### Preserve a Web Interface

The model must continue to support a web interface. The web interface should be able to:

- start a new simulation;
- choose model stage;
- run one tick;
- run N ticks;
- reset with a seed;
- inspect summary metrics;
- display the grid;
- color the grid by land use, rent, surplus, population, or commercial access;
- export the current state for Blender;
- download CSV diagnostics.

The web interface does not need to be visually elaborate, but it must remain functional and model-stage aware.

---

## Stage 0: Central Market and Farms

### Goal

Create a minimal spatial economy that produces a stable land-rent gradient from transport-cost arbitrage.

There is one central market. Farmers occupy lots. Each farm produces output and sells it at the central market. Transport costs increase with distance. Land rent is the residual surplus that a farmer can pay after production and transport costs.

### Core Formula

For crop `i` at distance `d` from the market:

```math
R_i(d) = y_i(p_i - \tau_i d) - k_i
```

where:

- `R_i(d)` = bid rent for crop `i` at distance `d`
- `y_i` = yield per lot
- `p_i` = output price at the central market
- `tau_i` = per-unit transport cost per distance unit
- `d` = distance to central market
- `k_i` = non-land production cost per lot

A farm should occupy a lot if its maximum crop bid rent is positive and greater than the current land rent.

### Model Entities

#### `CentralMarket`

Fields:

```julia
struct CentralMarket
    id::Int
    x::Int
    y::Int
    output_prices::Dict{Symbol, Float64}
end
```

The first implementation should use a single central market located at the grid center.

#### `CropType`

Fields:

```julia
struct CropType
    name::Symbol
    yield_per_lot::Float64
    market_price::Float64
    transport_cost_per_unit_distance::Float64
    production_cost_per_lot::Float64
end
```

Default single-crop setup:

```julia
CropType(
    :wheat,
    1.0,    # yield_per_lot
    10.0,   # market_price
    0.25,   # transport cost
    2.0     # production cost
)
```

#### `Farm`

Fields:

```julia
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
```

#### `Lot`

Extend or adapt existing lot state with:

```julia
land_use::Symbol          # :empty, :farm, :central_market, :residential, :commercial, :road
crop_type::Union{Symbol, Nothing}
distance_to_market::Float64
land_rent::Float64
farm_surplus::Float64
occupant_id::Union{Int, Nothing}
```

If the current `Lot` type already has overlapping fields, avoid duplication and add only missing fields.

---

## Stage 0 Dynamics

Each tick:

1. Compute distance from every lot to the central market.
2. For each empty or farm lot, compute agricultural bid rent for each crop.
3. Assign the crop with the highest positive bid rent.
4. Update land rent using direct clearing or a damped update rule.
5. Compute farm revenue, production cost, transport cost, rent paid, and surplus.
6. Record metrics.

### Recommended Rent Update

Use direct bid-rent clearing first:

```julia
lot.land_rent = max_bid_rent
```

If this is too discontinuous for visualization, add optional smoothing:

```julia
lot.land_rent = (1 - alpha) * lot.land_rent + alpha * max_bid_rent
```

Default:

```julia
agricultural_rent_adjustment_rate = 1.0
```

Start with direct clearing. Only introduce smoothing after the basic gradient is verified.

### Required Stage 0 Metrics

At each tick, collect:

- `tick`
- `farm_count`
- `occupied_farm_lots`
- `mean_land_rent`
- `max_land_rent`
- `mean_farm_surplus`
- `total_agricultural_output`
- `total_agricultural_transport_cost`
- `land_rent_distance_correlation`
- `land_rent_distance_slope`

The expected result is a negative relationship between land rent and distance from the central market.

---

## Stage 1: Multiple Crops and Land-Use Rings

### Goal

Add multiple crops with different prices, yields, costs, and transport intensities. The model should produce agricultural land-use rings.

Example crop defaults:

```julia
CropType(:vegetables, 1.0, 18.0, 0.70, 5.0)
CropType(:dairy,      1.0, 14.0, 0.45, 4.0)
CropType(:wheat,      1.0, 10.0, 0.25, 2.0)
CropType(:grazing,    1.0,  7.0, 0.10, 1.0)
```

Expected qualitative pattern:

- high-value / high-transport-cost crops near the center;
- low-value / low-transport-cost crops farther out;
- empty land beyond the zero-rent frontier.

### Required Stage 1 Metrics

Add:

- farm count by crop;
- mean distance by crop;
- mean rent by crop;
- crop ring ordering diagnostics.

A simple diagnostic should verify that the mean distance for high-transport-cost crops is lower than for low-transport-cost crops.

---

## Stage 2: Residential Households with Exogenous Central-Market Employment

### Goal

Introduce households without endogenous firms. The central market is the employer. Household income is exogenous. Residential rent emerges from willingness to pay for access to the central market.

### Household Utility

```math
U_h(x) = w_h - r_x - c_h d(x, market)
```

where:

- `w_h` = household wage or income;
- `r_x` = residential rent at lot `x`;
- `c_h` = commute cost per distance unit;
- `d(x, market)` = distance to central market.

Residential bid rent for a target reservation utility `U_bar`:

```math
r_x = w_h - U_bar - c_h d(x, market)
```

### Requirements

- Keep central-market employment exogenous at this stage.
- Do not add endogenous firms yet.
- Households can compete with farms for land.
- Land goes to the use with the highest bid rent: farm or residential.

### Land-Use Arbitration

For each lot:

```julia
best_ag_bid = max_crop_bid(lot)
best_res_bid = residential_bid(lot)

if best_res_bid > best_ag_bid && best_res_bid > 0
    land_use = :residential
elseif best_ag_bid > 0
    land_use = :farm
else
    land_use = :empty
end
```

This creates a simple urban core surrounded by agricultural land.

### Required Stage 2 Metrics

Add:

- population;
- housed households;
- mean residential rent;
- residential rent distance slope;
- residential rent distance correlation;
- residential radius;
- farm-to-residential boundary distance.

Expected result:

- residential rent declines with distance from central market;
- residential land occupies central lots if residential bid rent exceeds agricultural bid rent;
- farms remain outside the residential frontier.

---

## Stage 3: Simple Commercial Shops with Outside Wholesale Supply

### Goal

Add commercial shops that sell final goods to households. Shops buy inventory from outside the model at fixed wholesale cost. Do not add local I-O yet.

Commercial rent should emerge from consumer access.

### Commercial Expected Revenue

For lot `x`:

```math
A(x) = \sum_h \frac{income_h}{1 + \lambda d(x, home_h)}
```

Commercial bid rent:

```math
B_j(x) = \beta \cdot E[revenue_j(x)]
```

where:

- `A(x)` = consumer access at lot `x`;
- `lambda` = distance decay parameter;
- `beta` = commercial bid share.

### Requirements

- Shops use outside wholesale supply.
- Shops do not require local upstream firms.
- Shops may hire no workers initially, or may use fixed labor cost. Endogenous hiring comes in Stage 4.
- Commercial lots compete with residential and farm land through bid rent.
- Use the mean-normalized access scaling lesson from the previous model; do not anchor bids to the incumbent firm's current location.

### Commercial Bid Scaling

Use citywide mean access as the denominator:

```julia
access_scale = (candidate_access + 1.0) / (mean_access + 1.0)
```

Do not use:

```julia
candidate_access / incumbent_anchor_access
```

That older rule caused central incumbents to underbid for other central lots.

### Required Stage 3 Metrics

Add:

- shop count;
- mean commercial rent;
- commercial rent distance slope;
- commercial rent distance correlation;
- consumer access distance slope;
- unsold goods;
- shop revenue distribution.

Expected result:

- commercial rents peak near residential density and/or central access;
- commercial rent gradient appears after residential density exists;
- no B2B or I-O cold-start failure.

---

## Stage 4: Endogenous Shop Employment

### Goal

Allow shops to hire workers while preserving a stable outside employment option.

The central market remains the primitive outside employer. Workers prefer shop employment only when the net wage is better than the outside option.

### Requirements

- Workers receive outside income if not employed by a shop.
- Shops hire only when expected marginal revenue supports wages.
- Workers compare net wages after commute costs.
- Household consumption should not collapse when shop employment contracts.

### Outside Employment

Use outside employment as a permanent boundary condition, not as an emergency patch.

```julia
outside_wage = reservation_wage_ratio * base_wage
```

Default:

```julia
reservation_wage_ratio = 0.80
```

Expected behavior:

- workers always have some purchasing power;
- local shops can attract workers when location and wage make them competitive;
- demand does not collapse to zero during early ticks.

---

## Stage 5: Developers and Slow Stock Adjustment

### Goal

Introduce construction only after bid-rent fields are stable.

Developers should respond to persistent expected surplus, not one-tick price spikes.

### Principle

Fast variables:

- land rent;
- residential rent;
- commercial rent;
- shop goods prices;
- wages.

Slow variables:

- housing units;
- commercial floor space;
- roads;
- durable capital;
- firm count.

### Developer Rule

Build if expected capitalized rent exceeds construction cost:

```math
PV(R_x) > C_x
```

A simple implementation:

```julia
expected_rent = moving_average(lot.rent_history, developer_expectation_window)
should_build = expected_rent > construction_cost_per_unit * required_return
```

Default:

```julia
developer_expectation_window = 50
minimum_build_surplus_ticks = 20
```

Avoid allowing developers to react immediately to temporary rent spikes.

---

## Stage 6: Optional I-O Linkages

### Goal

Only after the previous stages are stable, reintroduce local supplier networks.

The previous three-tier I-O model should not be part of the initial cold start. Treat it as an optional advanced module.

### Requirements

- Base city must run without I-O.
- I-O should be toggleable.
- Outside supply remains available as an upper-cost boundary.
- Local suppliers compete against outside supply only when they can beat effective outside cost.
- Use the local supplier sweep logic: buy from all local suppliers in ascending effective cost order while they are cheaper than outside supply.

---

## Web Interface Requirements

The web interface should expose these controls:

### Simulation Controls

- `seed`
- `stage`
- `grid_width`
- `grid_height`
- `run_tick`
- `run_n_ticks`
- `reset`
- `export_blender_state`
- `download_lot_csv`
- `download_metrics_csv`

### Stage Selector

Available values:

```text
0_farms
1_multi_crop
2_residential
3_commercial_shops
4_endogenous_employment
5_developers
6_io_linkages
```

### Visualization Modes

- `land_use`
- `land_rent`
- `farm_surplus`
- `crop_type`
- `residential_rent`
- `commercial_rent`
- `consumer_access`
- `population_density`
- `shop_revenue`

### Web Grid Color Defaults

Use the same semantic colors as Blender:

| Layer | Hex |
|---|---:|
| Empty | `#6F7F6A` |
| Farm | `#DBC070` |
| Central market | `#8B2F2F` |
| Residential | `#4A78A8` |
| Commercial | `#7A4FA3` |
| Road | `#343434` |

---

## Diagnostics and Validation

Each stage should have a corresponding diagnostic script.

### Required Scripts

```text
scripts/diagnostics/stage0_farm_gradient.jl
scripts/diagnostics/stage1_crop_rings.jl
scripts/diagnostics/stage2_residential_gradient.jl
scripts/diagnostics/stage3_commercial_gradient.jl
scripts/diagnostics/stage4_employment_stability.jl
scripts/diagnostics/stage5_developer_stability.jl
```

### Stage 0 Pass Criteria

- land-rent distance slope < 0;
- land-rent distance correlation < 0;
- central lots have higher rent than peripheral lots;
- no NaN or infinite rents;
- farm surplus nonnegative for occupied farms.

### Stage 1 Pass Criteria

- crop rings emerge in the expected order;
- high-transport-cost crops have lower mean distance than low-transport-cost crops;
- no crop occupies lots where its bid rent is negative.

### Stage 2 Pass Criteria

- residential rent slope < 0;
- residential lots occupy central area if residential bid beats agricultural bid;
- farms occupy outer ring;
- household utility distribution is stable.

### Stage 3 Pass Criteria

- commercial rent slope < 0 or commercial rent peaks near consumer density center;
- shop revenue is positive for at least some shops;
- no goods-market collapse;
- commercial rents are finite and bounded.

### Stage 4 Pass Criteria

- employment grows gradually;
- outside employment prevents income collapse;
- consumption remains positive during early ticks;
- shop exits do not trigger total demand collapse.

### Stage 5 Pass Criteria

- construction responds slowly;
- rent spikes do not produce explosive overbuilding;
- vacancy and rents remain bounded;
- built density follows persistent demand.

---

## Implementation Notes for Refactor

### Recommended File Organization

Add a new module path rather than overwriting all existing urban machinery immediately.

Suggested files:

```text
src/CentralMarketModel.jl
src/Agriculture.jl
src/Crops.jl
src/ResidentialStage.jl
src/CommercialStage.jl
src/StageScheduler.jl
src/StageMetrics.jl
src/BlenderExport.jl
src/WebAPI.jl
```

If the existing architecture already has equivalent files, integrate carefully, but keep the staged model conceptually separate.

### Model Parameters

Add a stage-aware parameter block:

```julia
Base.@kwdef mutable struct StageModelParams
    stage::Symbol = :farms
    width::Int = 40
    height::Int = 40
    seed::Int = 42

    market_x::Union{Int, Nothing} = nothing
    market_y::Union{Int, Nothing} = nothing

    agricultural_rent_adjustment_rate::Float64 = 1.0
    distance_metric::Symbol = :manhattan

    household_count::Int = 0
    base_wage::Float64 = 10.0
    reservation_wage_ratio::Float64 = 0.80
    commute_cost_per_block::Float64 = 0.12

    commercial_bid_share::Float64 = 0.20
    consumer_access_decay::Float64 = 0.25
    outside_wholesale_cost::Float64 = 3.0

    developer_expectation_window::Int = 50
    minimum_build_surplus_ticks::Int = 20
end
```

### Stage Scheduler

Use a stage-aware scheduler:

```julia
function step!(state::ModelState)
    update_distances_to_market!(state)
    agriculture_phase!(state)

    if state.params.stage in [:residential, :commercial, :employment, :developers, :io]
        residential_phase!(state)
    end

    if state.params.stage in [:commercial, :employment, :developers, :io]
        consumer_access_phase!(state)
        commercial_shop_phase!(state)
    end

    if state.params.stage in [:employment, :developers, :io]
        labor_market_phase!(state)
    end

    if state.params.stage in [:developers, :io]
        developer_phase!(state)
    end

    if state.params.stage == :io
        io_phase!(state)
    end

    collect_stage_metrics!(state)
    state.tick += 1
end
```

---

## What Not To Do in the First Pass

Do not reintroduce these mechanisms in Stage 0–3:

- three-tier local I-O;
- firm ownership distributions;
- capital/process leases;
- commercial lease renewal;
- endogenous road construction;
- stochastic over-hiring;
- complex firm cash-flow bankruptcy;
- multiple commercial bid buffers;
- developer reactions to instantaneous rent.

These mechanisms can return after the staged model passes the diagnostics.

---

## First Coding Milestone

The first milestone is complete when the following command or equivalent works:

```julia
using UrbanABM

params = StageModelParams(
    stage = :farms,
    width = 40,
    height = 40,
    seed = 42
)

state = init_stage_model(params)

for t in 1:100
    step!(state)
end

write_lot_csv(state, "outputs/diagnostics/stage0_lots.csv")
write_stage_metrics_csv(state, "outputs/diagnostics/stage0_metrics.csv")
export_blender_state(state, "outputs/blender/stage0_state.json")
```

Expected result:

- farms occupy profitable lots around the central market;
- farms are colored straw in Blender;
- land rent declines with distance from the market;
- the web interface can display the same grid and metrics.

---

## Conceptual Summary

The central-market economy should be treated as the primitive source of value. Farms generate land rent from production surplus net of transport cost. Residential households are then added as central-market workers. Commercial shops are then added as sellers to households. Developers and I-O linkages come only after the simpler rent gradients are stable.

The main purpose of this rebuild is to avoid asking a fully endogenous circular-flow economy to bootstrap itself from random initial conditions. Start from a known spatial equilibrium, then add complexity one layer at a time.
