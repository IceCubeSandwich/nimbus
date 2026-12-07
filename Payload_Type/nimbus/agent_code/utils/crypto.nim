# Helpful functions for cryptography
# Only need to compile these functions
# when psk is defined

when defined(AESPSK):
    import nimcrypto/rijndael
    import nimcrypto/bcmode
    import nimcrypto/hmac
    import sysrandom
    import base64
    from sequtils import concat, repeat

    # Safe string <-> byte seq conversions.
    # The "zero-copy" cast/move trick from Nim issue #14810 is NOT safe here:
    # it leaves the source variable pointing at memory the new owner later
    # frees/reallocs, which corrupted the CBC IV on the SECOND decrypt call
    # (every get_tasking response after checkin came back garbled).
    proc toString*(buf: seq[byte]): string =
        result = newString(buf.len)
        if buf.len > 0:
            copyMem(addr result[0], unsafeAddr buf[0], buf.len)

    proc toByteSeq*(data: string): seq[byte] =
        result = newSeq[byte](data.len)
        if data.len > 0:
            copyMem(addr result[0], unsafeAddr data[0], data.len)

    # Unpad a buffer with bytes as defined in PKCS#7.
    # Returns an empty seq when the padding is malformed.
    proc unpad_buffer*(data: seq[byte], blockSize: uint): seq[byte] =
        if data.len == 0 or blockSize < 1 or (uint(data.len) mod blockSize) != 0:
            return @[]
        let paddingLength = int(data[^1])
        if paddingLength < 1 or uint(paddingLength) > blockSize or paddingLength > data.len:
            return @[]
        for i in (data.len - paddingLength) ..< data.len:
            if data[i] != byte(paddingLength):
                return @[]
        result = data[0 ..< data.len - paddingLength]

    proc pad_buffer*(data: seq[byte], blockSize: uint): seq[byte] =
        let neededBytes = blockSize - (uint(len(data)) mod blockSize)
        result = concat(data, repeat(byte(neededBytes), int(neededBytes)))

    proc genIV(length: int): seq[byte] =
        defer: closeRandom()
        var buffer = newSeq[byte](length)
        getRandomBytes(addr buffer[0], length)
        result = buffer

    proc encryptStr*(uuid: string, key: string, input: string): string =
        # So many hours in agony debugging this...
        # Make sure to use raw bytes of sha256 hash result not the string...
        var ctx: CBC[aes256]
        var iv = genIV(16)
        let keyBytes = toByteSeq(decode(key))
        ctx.init(keyBytes, iv)
        var cpInput = input
        var paddedInput = toByteSeq(cpInput)
        # pad plaintext
        var plain = pad_buffer(paddedInput, 16)
        let length = len(plain)
        var ecrypt = newSeq[uint8](length)
        ctx.encrypt(plain, ecrypt)
        let encrypted = concat(iv, ecrypt)
        var hctx1: HMAC[sha256]
        hctx1.init(decode(key))
        hctx1.update(toString(encrypted))
        var hmacres {.noinit.} = newSeq[byte](32)
        discard finish(hctx1, addr(hmacres[0]), 32)
        result = encode(concat(toByteSeq(uuid), encrypted, hmacres), false)
        ctx.clear()
        hctx1.clear()

    proc decryptStr*(uuid: string, key: string, input: string): string =
        # Get plaintext from base64 formatted enrypted input
        let decoded = decode(input)
        let uuidLen = len(uuid)
        let iv = decoded[uuidLen .. uuidLen + 15]
        let ciphertext = decoded[uuidLen + 16 .. len(decoded) - 33]
        let hmac = decoded[^32 .. ^1] # sha256 hmac at the end

        let encrypted = concat(toByteSeq(iv), toByteSeq(ciphertext))
        var hctx1: HMAC[sha256]
        hctx1.init(decode(key))
        hctx1.update(toString(encrypted))
        var hmacres {.noinit.} = newSeq[byte](32)
        discard finish(hctx1, addr(hmacres[0]), 32)
        hctx1.clear()

        if encode(hmac) == encode(hmacres):
            var ctx: CBC[aes256]
            let keystr = decode(key)
            ctx.init(keystr, iv)
            let length = len(ciphertext)
            var ecrypt = toByteSeq(ciphertext)
            var dcrypt = newSeq[uint8](length)
            ctx.decrypt(ecrypt, dcrypt)
            # strip PKCS#7 padding — returning the padded plaintext leaves
            # trailing bytes that break parseJson on every server response
            result = uuid & toString(unpad_buffer(dcrypt, 16))
            ctx.clear()
        else:
            when not defined(release):
                echo "Hash of hmac and encrypted blob do not match"
            result = ""
        
