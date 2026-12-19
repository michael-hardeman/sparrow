--  Cryptography for web applications, bound to the system's OpenSSL 3.0 or later. Nothing here is implemented
--  in Ada: every primitive is libcrypto's, and TLS (Sparrow.Tls) is libssl's.
--
--  Bytes in, bytes out: keys, digests, signatures and ciphertexts are String. Results are indexed from 1.
--
--  The packages here: Random, Hashes, Macs, Ciphers, Key_Derivation, Passwords, Public_Keys and Signatures.
--
--  SPARK: the specs carry contracts SPARK callers can rely on; the bodies call C and are not proved, except the
--  parser of stored hashes in Passwords. A call
--  that libcrypto refuses for reasons outside the caller's control (no memory, a provider not loaded) raises
--  Crypto_Error, as running out of memory raises Storage_Error.
with Ada.Finalization;
with System;

package Sparrow.Crypto with SPARK_Mode, Elaborate_Body is

   Crypto_Error : exception;

   --  The oldest OpenSSL this crate runs on (OPENSSL_VERSION_NUMBER of 3.0.0). Argon2id needs 3.2; before it,
   --  Passwords uses scrypt (see Key_Derivation.Argon2_Available).
   Minimum_Version : constant := 16#3000_0000#;

   --  Why OpenSSL Version (OpenSSL_version_num) named Name cannot be used, or "" when it can. When the library
   --  the program actually loads fails this, the elaboration of this package writes the reason to standard
   --  error and ends the program with exit status 1: an old OpenSSL is a setup problem, reported before any
   --  work starts rather than as a failure on the first password hash.
   function Version_Problem (Version : Long_Long_Integer; Name : String) return String is
     (if Version >= Minimum_Version then ""
      else "Sparrow needs OpenSSL 3.0 or later, and this program loaded "
           & Name (Name'First .. Name'First - 1 + Integer'Min (Name'Length, 256))   --  OpenSSL's own name for it
           & ". Install or update the system's OpenSSL package (libssl, openssl@3), then start it again.");

   --  Sha1 is broken for signatures and certificates: it is here only because protocols still name it
   --  (the WebSocket handshake). Use one of the others for anything that needs to resist an attacker.
   type Digest_Algorithm is (Sha256, Sha384, Sha512, Sha3_256, Blake2b_512, Sha1);

   function Digest_Length (Algorithm : Digest_Algorithm) return Positive is
     (case Algorithm is
         when Sha1                  => 20,
         when Sha256 | Sha3_256     => 32,
         when Sha384                => 48,
         when Sha512 | Blake2b_512  => 64);

   --  Equality that takes the same time wherever the first difference is (CRYPTO_memcmp). Lengths are not
   --  treated as secret.
   function Constant_Time_Equal (Left, Right : String) return Boolean
      with Post => Constant_Time_Equal'Result = (Left = Right);

   --  Lower-case hexadecimal, for logs, ETags and test vectors.
   function To_Hex (Data : String) return String
      with Pre  => Data'Length <= 2 ** 24,
           Post => To_Hex'Result'First = 1 and then To_Hex'Result'Length = 2 * Data'Length;

   ---------------------------------------------------------------------------------------------------------------
   --  Random bytes from OpenSSL's generator (RAND_bytes, seeded by the system): salts, nonces, keys, session
   --  identifiers.

   package Random
     with SPARK_Mode, Abstract_State => (Entropy with Synchronous, External), Initializes => Entropy
   is

      procedure Fill (Into : out String) with Global => (In_Out => Entropy);

      --  Count random bytes as Url_Safe Base64 without padding: a token safe in a URL, cookie or header.
      procedure Token (Byte_Count : Positive; Into : out String; Last : out Natural)
         with Global => (In_Out => Entropy),
              Pre    => Byte_Count <= 1024 and then Into'First = 1 and then Into'Length >= (Byte_Count + 2) / 3 * 4,
              Post   => Last <= Into'Last;

   end Random;

   ---------------------------------------------------------------------------------------------------------------
   --  Message digests (EVP_Digest).

   package Hashes with SPARK_Mode is

      function Hash (Algorithm : Digest_Algorithm; Data : String) return String
         with Post => Hash'Result'First = 1 and then Hash'Result'Length = Digest_Length (Algorithm);

   end Hashes;

   ---------------------------------------------------------------------------------------------------------------
   --  HMAC (RFC 2104) over any digest.

   package Macs with SPARK_Mode is

      function Hmac (Algorithm : Digest_Algorithm; Secret : String; Data : String) return String
         with Post => Hmac'Result'First = 1 and then Hmac'Result'Length = Digest_Length (Algorithm);

      --  A secret bound to its digest, to keep in a record (a JWT key, a cookie signer). No storage to free.
      type Hmac_Key is private;

      function To_Hmac_Key (Algorithm : Digest_Algorithm; Secret : String) return Hmac_Key;
      function Algorithm_Of (Key : Hmac_Key) return Digest_Algorithm;

      function Hmac (Key : Hmac_Key; Data : String) return String
         with Post => Hmac'Result'First = 1 and then Hmac'Result'Length = Digest_Length (Algorithm_Of (Key));

   private

      --  HMAC hashes a secret longer than the digest's block; one that long is stored hashed, which gives the
      --  same MACs. 144 is the largest block (SHA3-256: 136).
      Max_Secret : constant := 144;

      type Hmac_Key is record
         Algorithm : Digest_Algorithm := Sha256;
         Length    : Natural range 0 .. Max_Secret := 0;
         Secret    : String (1 .. Max_Secret) := [others => ASCII.NUL];
      end record;

      function Algorithm_Of (Key : Hmac_Key) return Digest_Algorithm is (Key.Algorithm);

   end Macs;

   ---------------------------------------------------------------------------------------------------------------
   --  Authenticated encryption: AES-256-GCM and ChaCha20-Poly1305, each with a 32-byte key, a 12-byte nonce and a
   --  16-byte tag.
   --
   --  A nonce must never repeat under one key. Draw it with Random.Fill and store it beside the sealed
   --  text; with random nonces, rotate a key before it has sealed about 2 ** 32 messages.

   package Ciphers with SPARK_Mode is

      type Aead_Algorithm is (Aes_256_Gcm, Chacha20_Poly1305);

      subtype Key_Bytes is String (1 .. 32);
      subtype Nonce_Bytes is String (1 .. 12);
      Tag_Length : constant := 16;
      Max_Length : constant := 2 ** 30;

      --  Plain encrypted, followed by the tag, which also covers Associated (sent or known in the clear).
      function Seal
        (Algorithm  : Aead_Algorithm;
         Key        : Key_Bytes;
         Nonce      : Nonce_Bytes;
         Plain      : String;
         Associated : String := "") return String
         with Pre  => Plain'Length <= Max_Length and then Associated'Length <= Max_Length,
              Post => Seal'Result'First = 1 and then Seal'Result'Length = Plain'Length + Tag_Length;

      --  The plain text of Sealed into Plain (First .. Last), or Valid = False when the tag does not match: the
      --  wrong key, nonce or associated data, or a changed text. Plain is cleared then.
      procedure Open
        (Algorithm  : Aead_Algorithm;
         Key        : Key_Bytes;
         Nonce      : Nonce_Bytes;
         Sealed     : String;
         Plain      : out String;
         Last       : out Natural;
         Valid      : out Boolean;
         Associated : String := "")
         with Pre  => Sealed'Length <= Max_Length + Tag_Length and then Associated'Length <= Max_Length
                      and then Plain'First = 1 and then Plain'Length >= Sealed'Length - Tag_Length,
              Post => (if Valid then Last = Sealed'Length - Tag_Length else Last = 0);

   end Ciphers;

   ---------------------------------------------------------------------------------------------------------------
   --  Keys from passwords and from other keys. For stored passwords use Passwords, which wraps Argon2id in a
   --  self-describing string.

   package Key_Derivation with SPARK_Mode is

      Max_Length : constant := 1024;

      --  PBKDF2 (RFC 8018) with HMAC over Algorithm. SCRAM-SHA-256 uses it with Sha256 and 32 bytes.
      function Pbkdf2
        (Algorithm  : Digest_Algorithm;
         Password   : String;
         Salt       : String;
         Iterations : Positive;
         Length     : Positive) return String
         with Pre  => Length <= Max_Length and then Password'Length <= 2 ** 30 and then Salt'Length <= 2 ** 30,
              Post => Pbkdf2'Result'First = 1 and then Pbkdf2'Result'Length = Length;

      --  HKDF (RFC 5869), extract then expand: keys for separate purposes from one secret.
      function Hkdf
        (Algorithm : Digest_Algorithm;
         Secret    : String;
         Salt      : String;
         Info      : String;
         Length    : Positive) return String
         with Pre  => Length <= Max_Length,
              Post => Hkdf'Result'First = 1 and then Hkdf'Result'Length = Length;

      --  scrypt (RFC 7914) with N = 2 ** Cost. Memory is about 128 * Block_Size * 2 ** Cost bytes.
      subtype Scrypt_Cost is Positive range 1 .. 24;
      function Scrypt
        (Password    : String;
         Salt        : String;
         Length      : Positive;
         Cost        : Scrypt_Cost := 15;
         Block_Size  : Positive := 8;
         Parallelism : Positive := 1) return String
         with Pre  => Length <= Max_Length and then Block_Size <= 64 and then Parallelism <= 16,
              Post => Scrypt'Result'First = 1 and then Scrypt'Result'Length = Length;

      --  Whether OpenSSL has Argon2id: 3.2 and later do. Fixed for the life of the program.
      function Argon2_Available return Boolean;

      --  Argon2id (RFC 9106). Memory in KiB; it takes that much memory and Iterations passes over it. Raises
      --  Crypto_Error where it is not Argon2_Available.
      subtype Argon2_Memory is Positive range 8 .. 4_194_304;   --  up to 4 GiB
      subtype Argon2_Iterations is Positive range 1 .. 1000;
      subtype Argon2_Lanes is Positive range 1 .. 64;
      function Argon2id
        (Password   : String;
         Salt       : String;
         Length     : Positive;
         Memory     : Argon2_Memory;
         Iterations : Argon2_Iterations;
         Lanes      : Argon2_Lanes := 1) return String
         with Pre  => Length in 4 .. Max_Length and then Salt'Length >= 8 and then Memory >= 8 * Lanes,
              Post => Argon2id'Result'First = 1 and then Argon2id'Result'Length = Length;

   end Key_Derivation;

   ---------------------------------------------------------------------------------------------------------------
   --  Stored passwords in the PHC string format, so a stored hash carries its own algorithm and parameters, and
   --  old ones keep verifying after the defaults change:
   --
   --     $argon2id$v=19$m=19456,t=2,p=1$<salt>$<hash>     where OpenSSL has Argon2id (3.2 or later)
   --     $scrypt$ln=15,r=8,p=3$<salt>$<hash>              on OpenSSL 3.0 and 3.1
   --
   --  Hash writes Argon2id when it can. Verify reads both. Needs_Rehash says yes to an scrypt hash once Argon2id
   --  is there, so moving to a newer OpenSSL upgrades each user's hash at their next login. The reverse does not
   --  work: an Argon2id hash cannot be checked without Argon2id, and Verify raises Crypto_Error rather than
   --  answer False and lock the user out unnoticed.
   --
   --  Hashing takes tens of milliseconds and tens of MiB: never call this on a reactor. Route it to a worker.

   package Passwords with SPARK_Mode is

      use Key_Derivation;

      type Algorithm is (Argon2id, Scrypt);

      --  Argon2id where Argon2_Available, else scrypt.
      function Preferred return Algorithm is (if Argon2_Available then Argon2id else Scrypt);

      type Cost is record
         Memory     : Argon2_Memory     := 19_456;   --  KiB; OWASP's minimum for Argon2id
         Iterations : Argon2_Iterations := 2;
         Lanes      : Argon2_Lanes      := 1;
      end record
         with Dynamic_Predicate => Cost.Memory >= 8 * Cost.Lanes;

      Default_Cost : constant Cost := (others => <>);

      --  scrypt's parameters, used where Argon2id is missing: N = 2 ** Log_N. The default is one of OWASP's
      --  settings (N = 2 ** 15, r = 8, p = 3): 32 MiB, comparable to Argon2id's default.
      subtype Scrypt_Block_Size is Positive range 1 .. 64;
      subtype Scrypt_Parallelism is Positive range 1 .. 16;
      type Fallback_Cost is record
         Log_N       : Scrypt_Cost        := 15;
         Block_Size  : Scrypt_Block_Size  := 8;
         Parallelism : Scrypt_Parallelism := 3;
      end record;

      Default_Fallback : constant Fallback_Cost := (others => <>);

      --  The memory a scrypt hash with these parameters takes, in KiB (128 * r * N bytes).
      function Memory_Of (Using : Fallback_Cost) return Long_Long_Integer is
        (Long_Long_Integer (Using.Block_Size) * 2 ** Using.Log_N / 8);

      --  Verify refuses stored hashes that ask for more than this, so a planted hash cannot exhaust memory.
      Max_Memory : constant Argon2_Memory := 1_048_576;   --  KiB: 1 GiB

      Max_Password_Length : constant := 4096;
      Max_Hash_Length     : constant := 128;
      Max_Stored_Length   : constant := 512;
      subtype Salt_Bytes is String (1 .. 16);

      --  A fresh stored hash of Password, with Kind's cost. Draw Salt with Random.Fill. Kind is
      --  there for tests and migrations; leave it to default.
      function Hash
        (Password : String;
         Salt     : Salt_Bytes;
         Using    : Cost          := Default_Cost;
         Fallback : Fallback_Cost := Default_Fallback;
         Kind     : Algorithm     := Preferred) return String
         with Pre  => Password'Length <= Max_Password_Length
                      and then Using.Memory <= Max_Memory
                      and then Memory_Of (Fallback) <= Long_Long_Integer (Max_Memory),
              Post => Hash'Result'First = 1 and then Hash'Result'Length <= Max_Hash_Length;

      --  Whether Password matches Stored, compared in constant time. False for a malformed hash or one whose
      --  parameters exceed Max_Memory. Raises Crypto_Error for an Argon2id hash where Argon2id is missing.
      function Verify (Password : String; Stored : String) return Boolean
        with Post => (if Verify'Result then Password'Length <= Max_Password_Length
                                        and then Stored'Length <= Max_Stored_Length);

      --  Whether Stored was made with another algorithm than Preferred, or another cost than Using (Argon2id)
      --  or Fallback (scrypt), or is malformed: rehash at the next login.
      function Needs_Rehash
        (Stored   : String;
         Using    : Cost          := Default_Cost;
         Fallback : Fallback_Cost := Default_Fallback) return Boolean
        with Post => (if not Needs_Rehash'Result then Stored'Length <= Max_Stored_Length);

   private

      --  A stored hash taken apart. The parser is proved in SPARK: no stored byte makes it raise or read outside
      --  the string, and an unreadable hash gives Valid = False.
      type Parsed (Valid : Boolean := False) is record
         case Valid is
            when True =>
               Kind       : Algorithm;
               Using      : Cost;            --  for Argon2id
               Fallback   : Fallback_Cost;   --  for scrypt
               Salt_First : Positive;        --  of the Base64 salt in the stored text
               Salt_Last  : Natural;
               Hash_First : Positive;
            when False =>
               null;
         end case;
      end record;

      function Parse (Stored : String) return Parsed
        with Post => (if Parse'Result.Valid then Stored'Length <= Max_Stored_Length);

   end Passwords;

   ---------------------------------------------------------------------------------------------------------------
   --  Public-key signatures as JSON Web Tokens use them: RSA with SHA-256 (RS256, PKCS #1 v1.5), ECDSA on P-256 with
   --  SHA-256 (ES256) and Ed25519 (EdDSA). Keys come from the parts a JWK carries, or from PEM.
   --
   --  A key is a reference to OpenSSL's: copying one is cheap, and a key may be used by several tasks at once.
   --  Building a key from bad parts gives an invalid key, not an exception: check Is_Valid.

   package Public_Keys with SPARK_Mode is

      type Key_Kind is
        (None,      --  an invalid key
         Rsa,       --  2048 bits or more; fewer are refused
         Ec_P256,
         Ed25519);

      ---------------------------------------------------------------------------------------------------------------
      --  Verifying

      type Public_Key is private;

      No_Public_Key : constant Public_Key;

      function Kind (Key : Public_Key) return Key_Kind;
      function Is_Valid (Key : Public_Key) return Boolean is (Kind (Key) /= None);

      --  From a JWK's parts, as bytes (big-endian numbers): RSA's n and e, P-256's x and y (32 bytes each),
      --  Ed25519's x (32 bytes). Bad lengths give No_Public_Key; a key of the matching kind otherwise.
      Max_Modulus_Bytes  : constant := 2048;
      Max_Exponent_Bytes : constant := 8;
      Coordinate_Bytes   : constant := 32;

      function Rsa_Key (Modulus, Exponent : String) return Public_Key
        with Post => (if Modulus'Length not in 1 .. Max_Modulus_Bytes
                        or else Exponent'Length not in 1 .. Max_Exponent_Bytes
                      then Rsa_Key'Result = No_Public_Key)
                     and then (if Is_Valid (Rsa_Key'Result) then Kind (Rsa_Key'Result) = Rsa);

      function Ec_P256_Key (X, Y : String) return Public_Key
        with Post => (if X'Length /= Coordinate_Bytes or else Y'Length /= Coordinate_Bytes
                      then Ec_P256_Key'Result = No_Public_Key)
                     and then (if Is_Valid (Ec_P256_Key'Result) then Kind (Ec_P256_Key'Result) = Ec_P256);

      function Ed25519_Key (X : String) return Public_Key
        with Post => (if X'Length /= Coordinate_Bytes then Ed25519_Key'Result = No_Public_Key)
                     and then (if Is_Valid (Ed25519_Key'Result) then Kind (Ed25519_Key'Result) = Ed25519);

      --  From PEM: "-----BEGIN PUBLIC KEY-----" (SubjectPublicKeyInfo) of any of the kinds above.
      Max_Pem_Length : constant := 1_000_000;

      function From_Pem (Text : String) return Public_Key
        with Post => (if Text'Length = 0 or else Text'Length > Max_Pem_Length
                      then From_Pem'Result = No_Public_Key);

      --  Whether Signed is Key's signature of Message: RSA's as it is, P-256's as the 64 bytes r then s (as in a
      --  JWS, not DER), Ed25519's 64 bytes. False for an invalid key.
      Signature_Bytes : constant := 64;

      function Verify (Key : Public_Key; Message : String; Signed : String) return Boolean
        with Post => (if not Is_Valid (Key) or else Signed'Length = 0
                        or else (Kind (Key) in Ec_P256 | Ed25519 and then Signed'Length /= Signature_Bytes)
                      then not Verify'Result);

      ---------------------------------------------------------------------------------------------------------------
      --  Signing, for tokens that others verify with the public key

      type Private_Key is private;

      function Kind (Key : Private_Key) return Key_Kind;
      function Is_Valid (Key : Private_Key) return Boolean is (Kind (Key) /= None);

      --  From PEM: "-----BEGIN PRIVATE KEY-----" (PKCS #8, unencrypted) of any of the kinds above.
      function Private_From_Pem (Text : String) return Private_Key
        with Post => (if Text'Length = 0 or else Text'Length > Max_Pem_Length
                      then not Is_Valid (Private_From_Pem'Result));

      --  From an Ed25519 seed (32 bytes, as Signatures takes).
      function Ed25519_Private (Seed : String) return Private_Key
        with Post => (if Seed'Length /= Coordinate_Bytes then not Is_Valid (Ed25519_Private'Result))
                     and then (if Is_Valid (Ed25519_Private'Result)
                               then Kind (Ed25519_Private'Result) = Ed25519);

      function Public_Of (Key : Private_Key) return Public_Key
        with Pre  => Is_Valid (Key),
             Post => (if Is_Valid (Public_Of'Result) then Kind (Public_Of'Result) = Kind (Key));

      --  Key's signature of Message, in the form Verify takes. Crypto_Error when OpenSSL fails.
      Max_Rsa_Signature_Bytes : constant := 1024;   --  an 8192-bit RSA signature at most

      function Sign (Key : Private_Key; Message : String) return String
        with Pre  => Is_Valid (Key),
             Post => Sign'Result'First = 1
                     and then Sign'Result'Length <= (if Kind (Key) = Rsa then Max_Rsa_Signature_Bytes
                                                     else Signature_Bytes);

   private

      pragma SPARK_Mode (Off);   --  a counted System.Address key handle held by a controlled type

      --  An EVP_PKEY, counted: Adjust takes a reference, Finalize gives one back.
      type Key_Reference is new Ada.Finalization.Controlled with record
         Handle : System.Address := System.Null_Address;
         Kind   : Key_Kind := None;
      end record;

      overriding procedure Adjust (This : in out Key_Reference);
      overriding procedure Finalize (This : in out Key_Reference);

      No_Reference : constant Key_Reference := (Ada.Finalization.Controlled with Handle => System.Null_Address,
                                                Kind => None);

      type Public_Key is record
         Reference : Key_Reference;
      end record;

      type Private_Key is record
         Reference : Key_Reference;
      end record;

      No_Public_Key : constant Public_Key :=
        (Reference => (Ada.Finalization.Controlled with Handle => System.Null_Address, Kind => None));

   end Public_Keys;

   ---------------------------------------------------------------------------------------------------------------
   --  Ed25519 signatures (RFC 8032): for tokens other services verify with only the public key.

   package Signatures with SPARK_Mode is

      subtype Private_Key is String (1 .. 32);   --  the seed; draw it with Random.Fill
      subtype Public_Key is String (1 .. 32);
      subtype Signature is String (1 .. 64);

      function Public_Of (Key : Private_Key) return Public_Key;
      function Sign (Key : Private_Key; Message : String) return Signature;

      --  False for a wrong signature, a malformed one (any length but 64) or an invalid public key.
      function Verify (Key : Public_Key; Message : String; Signed : String) return Boolean;

   end Signatures;

end Sparrow.Crypto;
