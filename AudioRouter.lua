ardour {
  ["type"] = "EditorAction",
  name = "AudioRouter",
  license = "GPL",
  author = "Joseph K. Lookinland",
  description = [[       This script lets you quickly route audio (directly or via
  Aux Send(s)) to/from one or more selected tracks/buses
  to a track/bus of your choosing, including a new one.
  (v1.0) (2026-12-1)]]
}

function factory () return function ()

  --------------------------------------------------------------------------
  -------------- Step 0: Establish User Configuration / Notes --------------
  --------------------------------------------------------------------------

  -- Set to "false" if you want *direct connections* to be the default setting for this script:
  local default_as_aux_send = true

  local dropdown_connect_types = {} -- A table for drop-down menu options.

  if default_as_aux_send then

    dropdown_connect_types["Option 1: Use Aux Send(s)"] = "aux"
    dropdown_connect_types["Option 2: Use Direct Connection(s)"] = "direct"

  else

    dropdown_connect_types["Option 1: Use Direct Connection(s)"] = "direct"
    dropdown_connect_types["Option 2: Use Aux Send(s)"] = "aux"

  end

  --[[  Thoughts for the future:
        1. It would be nice in the future to create a track/bus with the same number of inputs/outputs
        as the track(s)/bus(es) you're routing from.  For now though, stereo is the most common, and fine by me.

        2. Also, perhaps add feedback prevention logic?  It remains that Ardour allows for situations like:
        Buses A and B; A sends audio to B, and B sends audio to A.
  ]]

  ----------------------------------------------------------
  -------------- Step 1: Create Initial Popup --------------
  ----------------------------------------------------------
  
  local dialog = LuaDialog.Dialog(
    "AudioRouter (v1.0)",
    {
      { type = "heading", title = "What routing would you like to achieve?" },
      { type = "dropdown",
        key = "routing_direction",
        title = "Direction",
        values = {
          ["Option 1 - Route the current selection to a bus...                 "] = "route_to_bus", -- Spaces added to make dd-menu wider to accommodate Option 2.
          ["Option 2 - Route from a track/bus to the current selection..."] = "route_from_track_or_bus"
        },
      },
      {type = "dropdown", key = "routing_type", title = "Type", values = dropdown_connect_types},

    }
  )

  local popup1_result = dialog:run()
  if not popup1_result then return end -- Safeguard; not really necessary(?).

  -------------------------------------------------------------------
  -------------- Step 2: Collect Selected Tracks/Buses --------------
  -------------------------------------------------------------------

  local sel = Editor:get_selection()
  local routes = ARDOUR.RouteListPtr()
  local single_route_selected = false -- Will use later for final popup creation.
  local master_bus_selected = false
  local midi_route_used = false -- Used for special reminder text in final popup.

  if popup1_result["routing_type"] == "aux" then

    for r in sel.tracks:routelist():iter() do
      if r ~= Session:master_out() and (r:n_outputs():n_audio() > 0 or r:n_outputs():n_midi() > 0) then -- Can't attach an Aux Send to the Master bus.
        routes:push_back(r)                                                                             -- Attempting to do so will crash Ardour.     
        if r:n_outputs():n_midi() > 0 then
          midi_route_used = true
        end
      elseif r == Session:master_out() then
        master_bus_selected = true
      end
    end

    if master_bus_selected then -- Include a unique popup if the Master bus is selected...
      LuaDialog.Message(
        "Master Bus Selected!",
        "The Master Bus cannot have an Aux Send added to it!",
        LuaDialog.MessageType.Warning,
        LuaDialog.ButtonType.Close
      ):run()
      return
    end

  elseif popup1_result["routing_type"] == "direct" then -- Explicit.

    for r in sel.tracks:routelist():iter() do
      if r:n_outputs():n_audio() > 0 or r:n_outputs():n_midi() > 0 then -- CAN include the Master bus if direct connections are desired.
        routes:push_back(r)
        if r:n_outputs():n_midi() > 0 then
          midi_route_used = true
        end
      end
    end

  end

  if routes:size() == 0 then
    LuaDialog.Message(
      "No Routes Selected!",
      "Please select one or more tracks/buses.",
      LuaDialog.MessageType.Warning,
      LuaDialog.ButtonType.Close
    ):run()
    return
  end

  if routes:size() == 1 then -- Used later for final popup...
    single_route_selected = true
  end

  -- Build a table of selected route names:
  local selected_names = {}

  for r in routes:iter() do
    selected_names[r:name()] = true
  end

  ---------------------------------------------------------------------------------------------
  -------------- Step 3: Check if Ardour won't be able to make the Connection(s) --------------
  ---------------------------------------------------------------------------------------------

  if popup1_result["routing_direction"] == "route_from_track_or_bus" then

    for r in routes:iter() do
      local t = r:to_track()

      if not t:isnil() then -- Indicates that this particular route is a *track*; -not allowed in this case!

        LuaDialog.Message(
          "Track(s) Selected!",
          "Ardour cannot route audio to a track!\n\nPlease select ONLY buses for this action.",
          LuaDialog.MessageType.Warning,
          LuaDialog.ButtonType.Close
        ):run()
        return

      end
    end
  end

  -------------------------------------------------------------------------------
  -------------- Step 4. Gather Necessary Routes for Dropdown Menu --------------
  -------------------------------------------------------------------------------

  local route_values = {}
  local route_map = {}

  for r in Session:get_routes():iter() do -- Do for either routing option chosen...

    local t = r:to_track()

    if popup1_result["routing_type"] == "aux" then

      if t:isnil() -- Indicates that this particular route is a *bus* (not a track); collect buses for *either* selected option...
        and r ~= Session:master_out() -- Again, don't include the Master bus.
        and (r:n_outputs():n_audio() > 0 or r:n_outputs():n_midi() > 0) -- Includes midi buses.
        and not selected_names[r:name()] -- Prevents self-routing/feedback scenarios. (-Which Ardour does NOT block if you make
      then                               -- an Aux Send via a script like this! :O) -Should probably inform Robin (x42) about this...
        local name = r:name()
        route_values[name] = name -- Add appropriate bus name to table used for dd-menu.
        route_map[name] = r
      end

    else -- For direct connections...

      if t:isnil() -- Again, a bus.
        and (r:n_outputs():n_audio() > 0 or r:n_outputs():n_midi() > 0) -- CAN include the Master now.
        and not selected_names[r:name()] -- Prevent self-routing.
      then
        local name = r:name()
        route_values[name] = name
        route_map[name] = r
      end

    end

    if popup1_result["routing_direction"] == "route_from_track_or_bus" then -- Add tracks as well, but ONLY for this option...

      if not t:isnil() -- Is a *track*.
      and (r:n_outputs():n_audio() > 0 or r:n_outputs():n_midi() > 0) -- Includes midi tracks.
      and not selected_names[r:name()] -- Prevents self-routing/feedback scenarios.
      then
        local name = r:name()
        route_values[name] = name -- Add appropriate track name to table used for dd-menu.
        route_map[name] = r
      end

    end

  end

  -- Add explicit options for creating a new track and/or bus:
  route_values["--- Create New Audio Bus (Stereo) ---"] = "new_audio_bus" -- Due to the inclusion of "---" at the beginning, this will be
  route_values["--- Create New Midi Bus ---"] = "new_midi_bus"   -- shown as the topmost/'default' setting (~99% of the time).

  if popup1_result["routing_direction"] == "route_from_track_or_bus" then
    route_values["--- Create New Audio Track (Stereo) ---"] = "new_audio_track"
    route_values["--- Create New Midi Track ---"] = "new_midi_track"
  end

  ------------------------------------------------------------
  -------------- Step 5. Create Secondary Popup --------------
  ------------------------------------------------------------

  local popup2_result

  if popup1_result["routing_type"] == "aux" then

    if popup1_result["routing_direction"] == "route_to_bus" then

      local dialog = LuaDialog.Dialog(
        "Available Routes",
        {
          { type = "heading", title = "Please choose the bus you want to route to:" },
          { type = "dropdown",
            key = "route_choice",
            title = "Available Routes",
            values = route_values
          },
          { type = "fader",
            key = "gain",
            title = "Aux Send Level",
            default = 0 -- 0 dB
          }
        }
      )

      popup2_result = dialog:run()

    elseif popup1_result["routing_direction"] == "route_from_track_or_bus" then -- Being explicit here...

      local dialog = LuaDialog.Dialog(
        "Available Routes",
        {
          { type = "heading", title = "Please choose the track or bus you want to route from:" },
          { type = "dropdown",
            key = "route_choice",
            title = "Available Routes",
            values = route_values
          },
          { type = "fader",
            key = "gain",
            title = "Aux Send Level",
            default = 0 -- 0 dB
          }
        }
      )

      popup2_result = dialog:run()

    end

  elseif popup1_result["routing_type"] == "direct" then -- Being explicit here...

    if popup1_result["routing_direction"] == "route_to_bus" then

      local dialog = LuaDialog.Dialog(
        "Available Routes",
        {
          { type = "heading", title = "Please choose the bus you want to route to:" },
          { type = "dropdown",
            key = "route_choice",
            title = "Available Routes",
            values = route_values
          }
        }
      )

      popup2_result = dialog:run()

    elseif popup1_result["routing_direction"] == "route_from_track_or_bus" then -- Being explicit here...

      local dialog = LuaDialog.Dialog(
        "Available Routes",
        {
          { type = "heading", title = "Please choose the track or bus you want to route from:" },
          { type = "dropdown",
            key = "route_choice",
            title = "Available Routes",
            values = route_values
          }
        }
      )

      popup2_result = dialog:run()

    end

  end

  if not popup2_result then return end

  ------------------------------------------------------
  -------------- Step 6. Save the session --------------
  ------------------------------------------------------

  -- Precautionary; just in case something goes wrong and Ardour crashes somehow:
  Session:save_state("", false, false, false, false, false)

  ----------------------------------------------------------------------------
  -------------- Step 7. Establish the User-chosen Track or Bus --------------
  ----------------------------------------------------------------------------

  local chosen_route

  if popup2_result["route_choice"] == "new_audio_bus" then -- Create a new audio bus, if required (~following some of Robin's logic here)...

    local chn = 2
    local mst = Session:master_out()
    if not mst:isnil() then
      chn = mst:n_inputs():n_audio()
    end
    if chn == 0 then chn = 2 end

    local create_audio_bus = Session:new_audio_route(
      chn, chn,
      ARDOUR.RouteGroup(),
      1, "",
      ARDOUR.PresentationInfo.Flag.AudioBus,
      ARDOUR.PresentationInfo.max_order
    )

    chosen_route = create_audio_bus:front()

  elseif popup2_result["route_choice"] == "new_audio_track" then -- Create a new audio track, if required...

    local chn = 2
    local mst = Session:master_out()
    if not mst:isnil() then
      chn = mst:n_inputs():n_audio()
    end
    if chn == 0 then chn = 2 end

    local create_audio_track = Session:new_audio_track(
      chn, chn,
      ARDOUR.RouteGroup(),
      1, "",
      ARDOUR.PresentationInfo.max_order,
      ARDOUR.TrackMode.Normal
    )

    chosen_route = create_audio_track:front()

  elseif popup2_result["route_choice"] == "new_midi_bus" then -- Create a new midi bus, if required...

    local create_midi_bus = Session:new_midi_route(
      ARDOUR.RouteGroup(),
      1,
      "",
      false,
      ARDOUR.PluginInfo(),
      ARDOUR.PresetRecord(),
      ARDOUR.PresentationInfo.Flag.MidiBus,
      ARDOUR.PresentationInfo.max_order
    )
    
    chosen_route = create_midi_bus:front()

  elseif popup2_result["route_choice"] == "new_midi_track" then -- Create a new midi track, if required... 
  
    local create_midi_track = Session:new_midi_track(
      ARDOUR.ChanCount(ARDOUR.DataType.midi(), 1),
      ARDOUR.ChanCount(ARDOUR.DataType.midi(), 1),
      false,
      ARDOUR.PluginInfo(),
      ARDOUR.PresetRecord(),
      ARDOUR.RouteGroup(),
      1,
      "",
      ARDOUR.PresentationInfo.max_order,
      ARDOUR.TrackMode.Normal,
      false,
      false
    )
    
    chosen_route = create_midi_track:front()

  else

    chosen_route = route_map[popup2_result["route_choice"]] -- Establish the specific, *already-existing*, chosen track or bus to use.
  
  end

  if not chosen_route or chosen_route:isnil() then -- Something went very wrong...
    print("ERROR: Could not establish the chosen route!")
    return
  end

  ---------------------------------------------------------------------------------
  -------------- Step 8. Convert Aux Send 'Fader' dB to 0-to-1 Value --------------
  ---------------------------------------------------------------------------------

  local gain_db
  local linear_gain

  if popup1_result["routing_type"] == "aux" then -- No need to do this unless Aux Sends are being used...

    gain_db = popup2_result["gain"]
    linear_gain = 10 ^ (gain_db / 20)

  end

  -------------------------------------------------------------------
  -------------- Step 9. Make The Desired Connections --------------
  -------------------------------------------------------------------

  local created_count = 0 -- Counter to count created (i.e. new) connections made.
  local existing_count = 0 -- Counter to count existing connections.

  if popup1_result["routing_type"] == "aux" then

    if popup1_result["routing_direction"] == "route_to_bus" then

      for r in routes:iter() do

        local before = 0 -- Count sends BEFORE attempting to add a new Aux Send...
        while true do
          local s = r:nth_send(before)
          if s:isnil() then break end
          before = before + 1
        end

        r:add_aux_send(chosen_route, r:main_outs()) -- *Attempt* to add an Aux Send (-one to the chosen bus might already exist).

        local after = 0 -- Count sends AFTER attempting to add a new Aux Send...
        while true do
          local s = r:nth_send(after)
          if s:isnil() then break end -- Shouldn't be.
          after = after + 1
        end

        if after > before then -- Did Ardour actually create a new send? ...
          created_count = created_count + 1 -- If so, then add to the right counter.

          local lvl = r:send_level_controllable(before, false)
          if not lvl:isnil() then
            lvl:set_value(linear_gain, 1.0) -- Set the gain of the Aux Send, using the appropriately-converted "linear_gain" value.
          end
        else
          existing_count = existing_count + 1 -- If not, then add to the other counter.
        end
      end

    elseif popup1_result["routing_direction"] == "route_from_track_or_bus" then

      -- First do some name sorting, for convenience:
      local route_array = {}

      for r in routes:iter() do
        table.insert(route_array, r)
      end

      table.sort(route_array, function(a, b)
        return a:name():lower() < b:name():lower()
      end)
    
      for _, target in ipairs(route_array) do -- Again, should only be a *bus or buses* at this point...

        local before = 0
        while true do
          local cr = chosen_route:nth_send(before)
          if cr:isnil() then break end
          before = before + 1
        end
    
        -- Attempt to add and Aux Send FROM the source TO this selected bus:
        chosen_route:add_aux_send(target, chosen_route:main_outs())
    
        -- Count sends AFTER
        local after = 0
        while true do
          local cr = chosen_route:nth_send(after)
          if cr:isnil() then break end
          after = after + 1
        end
    
        if after > before then
          created_count = created_count + 1
    
          local lvl = chosen_route:send_level_controllable(before, false)
          if not lvl:isnil() then
            lvl:set_value(linear_gain, 1.0) -- Set gain.
          end
        else
          existing_count = existing_count + 1
        end
      end
    end

  elseif popup1_result["routing_type"] == "direct" then

    -- First create a reusable function:
    local function connect_audio_routes(source_route, target_route)

      local source_output = source_route:output()
      local target_input = target_route:input()

      local source_count = source_output:n_ports():n_audio()
      local target_count = target_input:n_ports():n_audio()

      -- Connect matching channel indices ONLY.
      -- If channel counts differ, the unmatched channels are left alone...
      local channel_count = math.min(source_count, target_count)

      if source_count ~= target_count then -------------- Should turn into actual popup?
        print("WARNING: Channel-count mismatch between " ..
          source_route:name() .. " and " .. target_route:name() ..
          " (" .. source_count .. " outputs, " ..
          target_count .. " inputs).")
      end

      for i = 0, channel_count - 1 do

        local source_port = source_output:audio(i)
        local target_port = target_input:audio(i)

        if source_port and not source_port:isnil()
          and target_port and not target_port:isnil() then

          local target_port_name = target_port:name()

          if source_port:connected_to(target_port_name) then

            existing_count = existing_count + 1

          else

            source_port:connect(target_port_name)

            -- Verify that Ardour actually established the connection.
            if source_port:connected_to(target_port_name) then
              created_count = created_count + 1
            else
              print("ERROR: Could not connect " ..
                source_port:name() .. " to " .. target_port_name)
            end

          end

        else
          print("ERROR: Could not retrieve audio port " .. i ..
            " for " .. source_route:name() ..
            " or " .. target_route:name())
        end

      end
    end

    -- Finally, make the connections as required:
    if popup1_result["routing_direction"] == "route_to_bus" then

      -- The selected routes are the *sources*, thus the chosen bus is the target:
      for r in routes:iter() do
        connect_audio_routes(r, chosen_route)
      end

    elseif popup1_result["routing_direction"] == "route_from_track_or_bus" then

      -- The chosen track/bus is the *source* this time, thus the selected routes are the targets:
      for target in routes:iter() do
        connect_audio_routes(chosen_route, target)
      end

    end

  end

  ---------------------------------------------------------------------------
  -------------- Step 10. Present the Final, Conditional Popup --------------
  ---------------------------------------------------------------------------

  local final_popup_title = ""
  local final_popup_main_text = ""
  local final_popup_midi_text = ""

  if popup2_result["route_choice"] == "new_midi_track" or popup2_result["route_choice"] == "new_midi_bus" then
    midi_route_used = true
  end

  if chosen_route:n_outputs():n_midi() > 0 then
    midi_route_used = true
  end

  if midi_route_used then -- Create specific text used in the final popup, only for situations involving midi...
    final_popup_midi_text =
      "\n\nNOTE: For MIDI tracks and buses, you may need to add additional audio ports to allow audio to pass through.  " ..
      "To do this, you can Left-click on the \"INPUT\" portion of a MIDI track or bus (near the top of its mixer strip), " ..
      "and use the \"Add audio port\" function."
  end

  -- Instead of creating a huge series of unique LuaDialog.Message() instances, I've collapsed this conditional logic down like so:
  if popup1_result["routing_type"] == "aux" then

    if single_route_selected then
      if created_count == 0 then
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "No Aux Send is needed!"
          final_popup_main_text = "The selected bus is already receiving an Aux Send from %s!\n%s" -- Second "%s" of for final_popup_midi_text.
        else -- route_to_bus direction!
          final_popup_title = "No Aux Send is needed!"
          final_popup_main_text = "The selected route already has an Aux Send to %s!\n%s"
        end
      else -- Some Aux Send was indeed created...
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "Success!"
          final_popup_main_text = "The selected bus is now receiving an Aux Send from %s!\n%s"
        else -- route_to_bus direction!
          final_popup_title = "Success!"
          final_popup_main_text = "The selected route now has an Aux Send to %s!\n%s"
        end
      end
    else -- If more than one route is/was selected...
      if created_count == 0 then
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "No Aux Sends are needed!"
          final_popup_main_text = "All of the selected buses are already receiving an Aux Send from %s!\n%s"
        else -- route_to_bus direction!
          final_popup_title = "No Aux Sends are needed!"
          final_popup_main_text = "All of the selected routes already have an Aux Send to %s!\n%s"
        end
      else -- Some Aux Send(s) was/were indeed created...
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "Success!"
          final_popup_main_text = "All of the selected buses are now receiving an Aux Send from %s!\n\n\n" ..
                                  "• New Aux Send(s) created: %d\n\n• Aux Send(s) that already existed: %d\n%s"
        else -- route_to_bus direction!
          final_popup_title = "Success!"
          final_popup_main_text = "All of the selected routes now have an Aux Send to %s!\n\n\n" ..
                                  "• New Aux Send(s) created: %d\n\n• Aux Send(s) that already existed: %d\n%s"
        end
      end
    end

  elseif popup1_result["routing_type"] == "direct" then -- Being explicit.

    if single_route_selected then
      if created_count == 0 then
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "No direct connection is needed!"
          final_popup_main_text = "The selected bus is already receiving a direct connection from %s!\n%s"
        else -- route_to_bus direction!
          final_popup_title = "No direct connection is needed!"
          final_popup_main_text = "The selected route already has a direct connection to %s!\n%s"
        end
      else -- Some direct connection was indeed created...
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "Success!"
          final_popup_main_text = "The selected bus is now receiving a direct connection from %s!\n%s"
        else -- route_to_bus direction!
          final_popup_title = "Success!"
          final_popup_main_text = "The selected route now has a direct connection to %s!\n%s"
        end
      end
    else -- If more than one route is/was selected...
      if created_count == 0 then
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "No direct connections are needed!"
          final_popup_main_text = "All of the selected buses are already receiving a direct connection from %s!\n%s"
        else -- route_to_bus direction!
          final_popup_title = "No direct connections are needed!"
          final_popup_main_text = "All of the selected routes already have a direct connection to %s!\n%s"
        end
      else -- Some direct connection(s) was/were indeed created...
        if popup1_result["routing_direction"] == "route_from_track_or_bus" then
          final_popup_title = "Success!"
          final_popup_main_text = "All of the selected buses are now receiving a direct connection from %s!\n\n\n" ..
                                  "• New direct connections created: %d\n\n• Direct connections that already existed: %d\n%s"
        else -- route_to_bus direction!
          final_popup_title = "Success!"
          final_popup_main_text = "All of the selected routes now have a direct connection to %s!\n\n\n" ..
                                  "• New direct connections created: %d\n\n• Direct connections that already existed: %d\n%s"
        end
      end
    end

  end

  -- Finally, manifest the conditional popup:
  if single_route_selected or created_count == 0 then

    LuaDialog.Message(
      final_popup_title,
      string.format(final_popup_main_text, chosen_route:name(), final_popup_midi_text),
      LuaDialog.MessageType.Info,
      LuaDialog.ButtonType.Close
    ):run()

  else

    LuaDialog.Message(final_popup_title,
      string.format(final_popup_main_text, chosen_route:name(), created_count, existing_count, final_popup_midi_text),
      LuaDialog.MessageType.Info,
      LuaDialog.ButtonType.Close
    ):run()

  end

end end

------------------------------------------------------------------
-------------- BONUS: Draw a Custom, 'Routing' Icon --------------
------------------------------------------------------------------

function icon(params) return function(ctx, width, height, fg)

  -- Drawing area; a centred square:
  local size = math.min(width, height) * 0.72
  local left = (width - size) / 2
  local top = (height - size) / 2

  -- Drawing style:
  ctx:save()
  ctx:set_source_rgba(ARDOUR.LuaAPI.color_to_rgba(fg))
  ctx:set_line_width(size * 0.065)
  ctx:set_line_cap(Cairo.LineCap.Round)

  -- Create three horizontal lines:
  for i = 0, 2 do

    local y = top + size * (0.22 + i * 0.28)

    -- Draw the line:
    ctx:move_to(left + size * 0.50, y)
    ctx:line_to(left + size * 0.88, y)
    ctx:stroke()

    -- Draw connection points at both ends:
    ctx:arc(left + size * 0.50, y, size * 0.075, 0, 2 * math.pi)
    ctx:fill()

    ctx:arc(left + size * 0.88, y, size * 0.075, 0, 2 * math.pi)
    ctx:fill()

  end

  -- Incoming line (to the left), connected to the middle horizontal line:
  local middle_y = top + size * 0.50

  ctx:move_to(left + size * 0.12, middle_y)
  ctx:line_to(left + size * 0.50, middle_y)
  ctx:stroke()

  -- Incoming connection point:
  ctx:arc(left + size * 0.12, middle_y, size * 0.075, 0, 2 * math.pi)
  ctx:fill()

  -- Vertical 'patch connection' line:
  ctx:move_to(left + size * 0.50, top + size * 0.22)
  ctx:line_to(left + size * 0.50, top + size * 0.78)
  ctx:stroke()

  ctx:restore()

end end
