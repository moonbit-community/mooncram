///|
async fn main {
  let args = @env.args()
  match args.get(1).unwrap_or("hello") {
    "hello" => @stdio.stdout.text.write("Hello, Moon Bit!\n")
    "args" => println(ToJson::to_json(args[2:].to_owned()).stringify())
    "context" => {
      @stdio.stdout.text.write(@env.get_env_var("MODE").unwrap_or("missing") + "\n")
      @stdio.stdout.text.write(@env.get_env_var("MOONCRAM_INHERITED").unwrap_or("missing") + "\n")
      @stdio.stdout.write(@fs.read_binary("relative.txt"))
      @stdio.stdout.write(@stdio.stdin.read_all())
    }
    "echo" => @stdio.stdout.write(@stdio.stdin.read_all())
    "status" => {
      @async.sleep(@string.parse_int(args.get(3).unwrap_or("100")))
      @env.exit(@string.parse_int(args[2]))
    }
    "check-env" => {
      assert_eq(@env.get_env_var(args[2]), Some(args[3]))
      println(args[3])
    }
    "check-env-echo" => {
      assert_eq(@env.get_env_var(args.get(3).unwrap_or("MODE")), Some(args[2]))
      @stdio.stdout.write(@stdio.stdin.read_all())
    }
    "check-file-echo" => {
      assert_eq(@fs.read_text("relative.txt"), args[2] + "\n")
      @stdio.stdout.write(@stdio.stdin.read_all())
    }
    "make-directory" => @fs.mkdir(args[2])
    "read-file" => @stdio.stdout.write(@fs.read_binary(args[2]))
    "write-file" => @fs.write_text(args[2], args[3])
    "write-lines" => @fs.write_text(args[2], args[3:].join("\n"))
    "relay" => {
      @stdio.stderr.text.write(args[2] + "\n")
      @stdio.stdout.write(@stdio.stdin.read_all())
    }
    "relay-tail" => {
      @stdio.stderr.text.write(args[2])
      @stdio.stdout.write(@stdio.stdin.read_all())
    }
    "dual-tail" => {
      @stdio.stdout.text.write("out")
      @stdio.stderr.text.write("err")
    }
    "dual-special" => {
      @stdio.stdout.text.write("@STDERR (ignore)\n")
      @stdio.stderr.text.write("@STDOUT\n")
    }
    "noisy-echo" => {
      for _ in 0..<128 {
        @stdio.stderr.text.write("e".repeat(8192))
      }
      @stdio.stdout.write(@stdio.stdin.read_all())
    }
    "binary" => {
      let bytes = Bytes::makei(8192, i => (i % 256).to_byte())
      for _ in 0..<128 {
        @stdio.stdout.write(bytes)
        @stdio.stderr.text.write("e".repeat(8192))
      }
    }
    "check-binary" => {
      for _ in 0..<128 {
        @stdio.stderr.text.write("e".repeat(8192))
      }
      let bytes = @stdio.stdin.read_all()
      assert_eq(bytes.length(), 8192 * 128)
      for i, byte in bytes {
        assert_eq(byte, (i % 256).to_byte())
      }
      println("all bytes preserved")
    }
    "raw" => @stdio.stdout.write(b"one\r\ntwo\r\n\x00\xff")
    "check-raw" => {
      assert_eq(@stdio.stdin.read_all(), b"one\r\ntwo\r\n\x00\xff")
      println("raw bytes preserved")
    }
    "check-eof" => {
      assert_eq(@stdio.stdin.read_all().length(), 0)
      println("EOF")
    }
    "check-large-stdout" => {
      let bytes = @stdio.stdin.read_all()
      assert_eq(bytes.length(), 8192 * 128 + 1)
      for byte in bytes[:bytes.length() - 1] {
        assert_eq(byte, b'o')
      }
      assert_eq(bytes[bytes.length() - 1], b'\n')
      println("large stdout preserved")
    }
    "streams" => {
      @stdio.stdout.text.write("one\n")
      @stdio.stderr.text.write("two\n")
      @stdio.stdout.text.write("three\n")
      @env.exit(2)
    }
    "large" => {
      let out = "o".repeat(8192)
      let err = "e".repeat(8192)
      for _ in 0..<128 {
        @stdio.stdout.text.write(out)
        @stdio.stderr.text.write(err)
      }
      @stdio.stdout.text.write("\n")
      @stdio.stderr.text.write("\n")
    }
    "special" => @stdio.stdout.text.write("$ ./fake.mbtx\n[2]\n```\n\nvalue (regex)\n\u001b[31m\t\r\u0000😀  \nlast" )
    "crlf" => @stdio.stdout.text.write("one\r\ntwo\r\n")
    "setup" => @fs.write_text("side-effect.txt", "side effect preserved\n")
    "read" => @stdio.stdout.write(@fs.read_binary("side-effect.txt"))
    "mutate" => @fs.write_text("mutate.md", "changed by command\n")
    "slow" => {
      let filename = args.get(2).unwrap_or("slow-finished.txt")
      @fs.write_text(filename + ".started", "started")
      @async.sleep(5000)
      @fs.write_text(filename, "finished")
    }
    "split-utf8" => {
      @stdio.stdout.write(b"\xf0\x9f")
      @async.sleep(20)
      @stdio.stdout.write(b"\x98\x80")
    }
    "invalid-utf8" => @stdio.stdout.write(b"\xff")
    "invalid-stderr" => @stdio.stderr.write(b"\xff")
    _ => @env.exit(3)
  }
}
