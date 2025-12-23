import gleam/json

pub type User {
  User(
    id: String,
    identity_key: String,
    // public key (base64, or whatever format you use)
  )
}

pub type EncryptedMessage {
  EncryptedMessage(
    room_id: String,
    from: String,
    ciphertext: String,
    nonce: String,
    scheme: String,
  )
}
