+++
title = "HTTP"
chapter = false
weight = 102
+++

## Summary

The `nimbus` agent uses HTTP POST messages for the initial checkin and for
sending tasking responses, and HTTP GET messages with a query parameter of
`q` (by default) for getting tasking and requesting download chunks.

## Details

- Default URIs are `index` (GET) and `data` (POST); both the URIs and the
  query parameter name (`query_path_name`, default `q`) are configurable per
  payload. All requests are reverse-proxied by the profile to Mythic, so
  these values are cosmetic/opsec rather than routing requirements.
- Messages are base64 in both directions: standard base64 in POST bodies,
  URL-safe base64 in GET query parameters. With `AESPSK = aes256_hmac`
  (default) the payload is additionally AES-256-CBC encrypted with
  HMAC-SHA256 authentication using the build-time key.
- `callback_host` must use the **`http://`** scheme — the agent does not
  implement TLS. The builder refuses `https://` callback hosts. Set the host
  to your Mythic server's address and `callback_port` to the profile's
  listening port (default 80).
- `User-Agent` and `Host` headers come from the profile's `headers`
  dictionary parameter.
- `callback_interval` (seconds) and `callback_jitter` (percent) control the
  beacon dwell and are honored by the agent; `killdate` is evaluated against
  the target machine's local date.
