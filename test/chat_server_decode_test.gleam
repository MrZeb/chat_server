import chat_server
import gleeunit/should

// or whatever module holds the decoder

pub fn decode_join_test() {
  let json = "{\"type\":\"join\",\"room\":\"general\"}"

  let result = chat_server.decode_client_command(json)

  should.equal(result, Ok(chat_server.Join("general")))
}

pub fn decode_leave_test() {
  let json = "{\"type\":\"leave\",\"room\":\"general\"}"

  let result = chat_server.decode_client_command(json)

  should.equal(result, Ok(chat_server.Leave("general")))
}

pub fn decode_message_test() {
  let json = "{\"type\":\"message\",\"room\":\"general\",\"payload\":\"abc\"}"

  let result = chat_server.decode_client_command(json)

  should.equal(result, Ok(chat_server.Message("general", "abc")))
}

pub fn decode_unknown_type_fails_test() {
  let json = "{\"type\":\"wat\",\"room\":\"general\"}"
  let result = chat_server.decode_client_command(json)
  should.be_error(result)
}

pub fn decode_missing_payload_fails_test() {
  let json = "{\"type\":\"message\",\"room\":\"general\"}"
  let result = chat_server.decode_client_command(json)
  should.be_error(result)
}
