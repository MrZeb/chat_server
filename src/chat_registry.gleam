import chat_types.{type ChatCommand, Deliver}
import gleam/dict.{type Dict}
import gleam/erlang/process
import gleam/list
import gleam/otp/actor
import logging

pub type RegistryMsg {
  Join(room_id: String, client: process.Subject(ChatCommand))
  Leave(room_id: String, client: process.Subject(ChatCommand))
  RoomBroadcast(room_id: String, text: String)
}

pub type State {
  State(rooms: Dict(String, List(process.Subject(ChatCommand))))
}

pub fn start() {
  let assert Ok(started) =
    actor.new(State(dict.new()))
    |> actor.on_message(handle_msg)
    |> actor.start

  // IMPORTANT: return the value you use with actor.send
  started
}

fn handle_msg(state: State, msg: RegistryMsg) -> actor.Next(State, RegistryMsg) {
  case msg {
    Join(room_id, client) -> {
      logging.log(logging.Info, "Client joined room " <> room_id)

      let clients = case dict.get(state.rooms, room_id) {
        Ok(existing) -> existing
        Error(_) -> []
      }

      let rooms = dict.insert(state.rooms, room_id, [client, ..clients])
      actor.continue(State(rooms))
    }

    Leave(room_id, client) -> {
      logging.log(logging.Info, "Client left room " <> room_id)

      let clients = case dict.get(state.rooms, room_id) {
        Ok(existing) -> existing
        Error(_) -> []
      }

      let updated_clients = list.filter(clients, fn(c) { c != client })
      let rooms = case updated_clients {
        [] -> dict.delete(state.rooms, room_id)
        _ -> dict.insert(state.rooms, room_id, updated_clients)
      }
      actor.continue(State(rooms))
    }

    RoomBroadcast(room_id, text) -> {
      case dict.get(state.rooms, room_id) {
        Ok(clients) ->
          list.each(clients, fn(client) { process.send(client, Deliver(text)) })
        Error(_) -> Nil
      }
      actor.continue(state)
    }
  }
}

pub fn join(registry, room_id: String, client: process.Subject(ChatCommand)) {
  actor.send(registry, Join(room_id, client))
}

pub fn leave(registry, room_id: String, client: process.Subject(ChatCommand)) {
  actor.send(registry, Leave(room_id, client))
}

pub fn broadcast(registry, room_id: String, text: String) {
  actor.send(registry, RoomBroadcast(room_id, text))
}
