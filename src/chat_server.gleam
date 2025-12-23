import chat_registry
import chat_types.{type ChatCommand, Deliver}
import gleam/bytes_tree
import gleam/dict
import gleam/dynamic/decode
import gleam/erlang/process
import gleam/http/request.{type Request}
import gleam/http/response.{type Response}
import gleam/io
import gleam/json
import gleam/option.{type Option, None, Some}
import gleam/result
import logging
import mist.{type Connection, type ResponseData, type WebsocketConnection}

pub fn main() {
  logging.configure()
  logging.set_level(logging.Info)

  let not_found =
    response.new(404)
    |> response.set_body(mist.Bytes(bytes_tree.new()))

  let started = chat_registry.start()
  let registry = started.data

  let router = fn(req: Request(Connection)) -> Response(ResponseData) {
    case request.path_segments(req) {
      [] ->
        // Simple status endpoint
        response.new(200)
        |> response.set_body(mist.Bytes(bytes_tree.from_string("OK")))

      ["ws"] ->
        // WebSocket endpoint for chat
        start_chat_ws(req, registry)

      _ -> not_found
    }
  }

  let assert Ok(_server) =
    router
    |> mist.new
    |> mist.bind("0.0.0.0")
    |> mist.port(4000)
    |> mist.start

  io.println("Chat server listening on ws://localhost:4000/ws")
  process.sleep_forever()
}

pub type WsState {
  WsState(subject: process.Subject(ChatCommand), room_id: Option(String))
}

fn start_chat_ws(req: Request(Connection), registry) -> Response(ResponseData) {
  mist.websocket(
    request: req,
    on_init: fn(_conn: WebsocketConnection) {
      let subject: process.Subject(ChatCommand) = process.new_subject()

      let selector =
        process.new_selector()
        |> process.select(subject)

      #(WsState(subject, None), Some(selector))
    },
    on_close: fn(_state) { logging.log(logging.Info, "WebSocket closed") },
    handler: fn(state: WsState, message, conn) {
      handle_ws_message(state, message, conn, registry)
    },
  )
}

fn handle_ws_message(
  state: WsState,
  message: mist.WebsocketMessage(ChatCommand),
  conn: WebsocketConnection,
  registry,
) {
  case message {
    mist.Text(text) -> {
      case decode_client_command(text) {
        Ok(Join(room)) -> chat_registry.join(registry, room, state.subject)

        Ok(Leave(room)) -> chat_registry.leave(registry, room, state.subject)

        Ok(Message(room, payload)) ->
          chat_registry.broadcast(registry, room, payload)

        Error(_) -> Nil
      }
      mist.continue(state)
    }

    mist.Custom(Deliver(payload)) -> {
      let assert Ok(_) = mist.send_text_frame(conn, payload)
      mist.continue(state)
    }

    mist.Closed | mist.Shutdown -> mist.stop()

    _ -> mist.continue(state)
  }
}

pub type ClientCommand {
  Join(String)
  Leave(String)
  Message(String, String)
  // room, payload
}

fn client_command_decoder() -> decode.Decoder(ClientCommand) {
  decode.field("type", decode.string, fn(type_) {
    decode.field("room", decode.string, fn(room) {
      case type_ {
        "join" -> decode.success(Join(room))

        "leave" -> decode.success(Leave(room))

        "message" ->
          decode.field("payload", decode.string, fn(payload) {
            decode.success(Message(room, payload))
          })

        _ -> decode.failure(Join(""), expected: "join | leave | message")
      }
    })
  })
}

pub fn decode_client_command(
  text: String,
) -> Result(ClientCommand, json.DecodeError) {
  json.parse(from: text, using: client_command_decoder())
}
