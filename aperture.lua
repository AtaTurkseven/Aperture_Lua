#!/usr/bin/env lua

local WIDTH = 34
local HEIGHT = 17

-- Terminal characters are usually taller than they are wide.
local CHARACTER_ASPECT = 0.50

local BLADE_COUNT = 8
local ARC_SEGMENTS = 12

-- Smaller value = narrower blades and larger gaps.
-- 1.00 = no additional gap
-- 0.85 = small gap
-- 0.74 = medium/large gap
-- 0.60 = very large gap
local BLADE_WIDTH_SCALE = 0.85

local FRAME_DELAY = 0.035
local ROTATION_SPEED = math.rad(1.2)

local BLUE = "\27[38;2;0;153;255m"
local WHITE = "\27[1;37m"
local DIM_WHITE = "\27[2;37m"
local RESET = "\27[0m"

local FULL_CIRCLE = math.pi * 2
local BLADE_ANGLE = FULL_CIRCLE / BLADE_COUNT

local rotation = 0


local function sleep(seconds)
    os.execute(string.format("sleep %.3f", seconds))
end


local function rotate_point(point, angle)
    local cosine = math.cos(angle)
    local sine = math.sin(angle)

    return {
        x = point.x * cosine - point.y * sine,
        y = point.x * sine + point.y * cosine,
    }
end


local function build_base_blade()
    local blade = {}

    -- Outer curved edge angles.
    local outer_left_angle = math.rad(-110.3)
    local outer_right_angle = math.rad(-68.6)

    -- Outer-left corner.
    blade[#blade + 1] = {
        x = math.cos(outer_left_angle),
        y = math.sin(outer_left_angle),
    }

    -- Inner aperture point.
    blade[#blade + 1] = {
        x = 0.465,
        y = -0.379,
    }

    -- Outer-right corner.
    blade[#blade + 1] = {
        x = math.cos(outer_right_angle),
        y = math.sin(outer_right_angle),
    }

    -- Curved outer edge.
    for index = 1, ARC_SEGMENTS - 1 do
        local progress = index / ARC_SEGMENTS

        local angle =
            outer_right_angle
            + (outer_left_angle - outer_right_angle) * progress

        blade[#blade + 1] = {
            x = math.cos(angle),
            y = math.sin(angle),
        }
    end

    -- The base blade points downward, so X is its sideways axis.
    -- Compressing X narrows the blade while keeping its radial length.
    for _, point in ipairs(blade) do
        point.x = point.x * BLADE_WIDTH_SCALE
    end

    return blade
end


local BASE_BLADE = build_base_blade()


local function build_rotated_blades(angle_offset)
    local blades = {}

    for blade_index = 0, BLADE_COUNT - 1 do
        local angle =
            angle_offset
            + blade_index * BLADE_ANGLE

        local polygon = {}

        for point_index, point in ipairs(BASE_BLADE) do
            polygon[point_index] =
                rotate_point(point, angle)
        end

        blades[#blades + 1] = polygon
    end

    return blades
end


local function point_inside_polygon(x, y, polygon)
    local inside = false
    local previous_index = #polygon

    for current_index = 1, #polygon do
        local current = polygon[current_index]
        local previous = polygon[previous_index]

        local crosses_horizontal_line =
            (current.y > y) ~= (previous.y > y)

        if crosses_horizontal_line then
            local intersection_x =
                (previous.x - current.x)
                * (y - current.y)
                / (previous.y - current.y)
                + current.x

            if x < intersection_x then
                inside = not inside
            end
        end

        previous_index = current_index
    end

    return inside
end


local function point_inside_logo(x, y, blades)
    -- Reject points outside the logo's circular boundary.
    if x * x + y * y > 1.02 then
        return false
    end

    for _, polygon in ipairs(blades) do
        if point_inside_polygon(x, y, polygon) then
            return true
        end
    end

    return false
end


local function coverage_character(coverage)
    if coverage < 0.125 then
        return " "
    elseif coverage < 0.375 then
        return "░"
    elseif coverage < 0.625 then
        return "▒"
    elseif coverage < 0.875 then
        return "▓"
    end

    return "█"
end


-- Nine samples per terminal character provide basic antialiasing.
local SAMPLE_OFFSETS = {
    { x = 0.20, y = 0.20 },
    { x = 0.50, y = 0.20 },
    { x = 0.80, y = 0.20 },

    { x = 0.20, y = 0.50 },
    { x = 0.50, y = 0.50 },
    { x = 0.80, y = 0.50 },

    { x = 0.20, y = 0.80 },
    { x = 0.50, y = 0.80 },
    { x = 0.80, y = 0.80 },
}


local function pixel_to_logo_space(column, row, offset)
    local x =
        (
            column
            - 1
            + offset.x
            - WIDTH / 2
        )
        * 2
        * CHARACTER_ASPECT
        / HEIGHT

    local y =
        (
            row
            - 1
            + offset.y
            - HEIGHT / 2
        )
        * 2
        / HEIGHT

    return x, y
end


local function render_logo(angle_offset)
    local blades = build_rotated_blades(angle_offset)
    local output = {}

    for row = 1, HEIGHT do
        local line = {}

        for column = 1, WIDTH do
            local filled_samples = 0

            for _, offset in ipairs(SAMPLE_OFFSETS) do
                local x, y =
                    pixel_to_logo_space(
                        column,
                        row,
                        offset
                    )

                if point_inside_logo(x, y, blades) then
                    filled_samples =
                        filled_samples + 1
                end
            end

            local coverage =
                filled_samples / #SAMPLE_OFFSETS

            line[#line + 1] =
                coverage_character(coverage)
        end

        output[#output + 1] =
            table.concat(line)
    end

    return table.concat(output, "\n")
end


local function centered_text(text)
    local padding =
        math.max(
            0,
            math.floor((WIDTH - #text) / 2)
        )

    return string.rep(" ", padding) .. text
end


-- Clear the terminal.
io.write("\27[2J")

-- Disable output buffering.
io.stdout:setvbuf("no")


while true do
    -- Return cursor to top-left.
    io.write("\27[H")

    io.write(BLUE)
    io.write(render_logo(rotation))

    io.write("\n\n")

    io.write(WHITE)
    io.write(
        centered_text(
            "APERTURE SCIENCE LABORATORIES"
        )
    )
    io.write("\n")

    io.write(DIM_WHITE)
    io.write(
        centered_text(
            "WE DO WHAT WE MUST"
        )
    )
    io.write("\n")

    io.write(RESET)
    io.flush()

    rotation = rotation + ROTATION_SPEED

    if rotation >= FULL_CIRCLE then
        rotation = rotation - FULL_CIRCLE
    end

    sleep(FRAME_DELAY)
end
