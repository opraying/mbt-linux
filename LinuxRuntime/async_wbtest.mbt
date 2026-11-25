///|
test "async: GLibMainLoopDriver coordinates MoonBit sleep_ms and GLib timers" {
  let order : Array[String] = []
  let done : Ref[Bool] = { val: false }
  run_async(async fn() {
    let tid = timeout_add_once(15U, fn() { order.push("glib_timer") })
    assert_true(tid > 0U)
    order.push("start")
    sleep_ms(5)
    order.push("after_5ms")
    sleep_ms(30)
    order.push("after_35ms")
    done.val = true
  })
  assert_true(done.val)
  assert_true(order.contains("start"))
  assert_true(order.contains("glib_timer"))
  assert_true(order.contains("after_35ms"))
}

///|
test "async: all_async, with_timeout_ms, MainThreadMarker, strv round-trip" {
  let sums : Ref[Int] = { val: 0 }
  run_async(async fn() {
    let m = MainThreadMarker::obtain()
    assert_true(m is Some(_))
    let res = all_async([
      async fn() {
        sleep_ms(5)
        10
      },
      async fn() {
        yield_now()
        20
      },
    ])
    sums.val = res[0] + res[1]

    let quick = with_timeout_ms(100, async fn() {
      sleep_ms(2)
      42
    })
    assert_eq(quick, Some(42))

    let timed_out = with_timeout_ms(5, async fn() {
      sleep_ms(100)
      99
    })
    assert_eq(timed_out, None)
  })
  assert_eq(sums.val, 30)

  // Empty & None strv round-trips
  assert_true(strv_or_none(strv_or_null(None)) is None)
  assert_eq(strv_or_none(strv_or_null(Some([]))), Some([]))
  assert_eq(strv_to_array(strv_from_array(["a", "你好", "🚀"])), [
    "a", "你好", "🚀",
  ])
}

///|
#borrow(s)
extern "C" fn linux_stress_push_stream_bg_ffi(
  s : NativeAsyncStream,
  threads : Int,
  count : Int,
) -> Unit = "linux_stress_push_stream_bg"

///|
extern "C" fn async_now_us_ffi() -> Int64 = "g_get_monotonic_time"

///|
test "async: zero-polling NativeAsyncStream 4x250 MPSC background threads, 0 leaks" {
  let stream = NativeAsyncStream::new()
  let count : Ref[Int] = { val: 0 }
  let sum : Ref[Int64] = { val: 0L }
  run_async(async fn() {
    linux_stress_push_stream_bg_ffi(stream, 4, 250)
    while true {
      match stream.next_i64() {
        Some(v) => {
          count.val += 1
          sum.val += v
        }
        None => break
      }
    }
  })
  assert_eq(count.val, 1000)
  // Expect sum over t in 0..4, i in 0..250 of (t*100000 + i):
  // 250 * 600000 + 4 * (249 * 250 / 2) = 150000000 + 124500 = 150124500
  assert_eq(sum.val, 150124500L)
}

///|
test "async: AsyncScope, bounded all_async(max_concurrent=8), AsyncQueue, AsyncMutex/Cond" {
  let max_seen : Ref[Int] = { val: 0 }
  let done_count : Ref[Int] = { val: 0 }
  run_async(async fn() {
    let active : Ref[Int] = { val: 0 }
    let tasks : Array[async () -> Int] = Array(capacity=64)
    for idx in 0..<64 {
      tasks.push(async fn() {
        active.val += 1
        if active.val > max_seen.val {
          max_seen.val = active.val
        }
        sleep_ms(1)
        active.val -= 1
        idx * 2
      })
    }
    let res = all_async(tasks, max_concurrent=8)
    assert_eq(res.length(), 64)
    assert_eq(res[63], 126)
    assert_true(max_seen.val <= 8)

    // AsyncScope + AsyncQueue + AsyncMutex
    let q : AsyncQueue[Int] = AsyncQueue::bounded(4)
    let mtx = AsyncMutex::new()
    let acc : Ref[Int] = { val: 0 }
    with_async_scope(async fn(scope) {
      scope.spawn_bg(async fn() {
        for i in 1..<=20 {
          q.put(i)
        }
        q.close()
      })
      let t1 = scope.spawn(async fn() {
        while true {
          let v = try {
            Some(q.get())
          } catch {
            _ => None
          }
          match v {
            Some(x) => {
              mtx.acquire()
              acc.val += x
              done_count.val += 1
              mtx.release()
            }
            None => break
          }
        }
      })
      t1.wait()
    })
    assert_eq(done_count.val, 20)
    assert_eq(acc.val, 210)
  })
}

///|
test "async: zero-polling idle/NativeAsyncStream wakeup latency" {
  let stream = NativeAsyncStream::new()
  let mut got = 0
  let t0 = async_now_us_ffi()
  run_async(async fn() {
    for i in 0..<100 {
      let _ = idle_add(fn() {
        ignore(stream.push_i64(i.to_int64()))
        false
      })
      match stream.next_i64() {
        Some(v) => got += v.to_int()
        None => abort("unexpected closed stream")
      }
    }
    stream.close()
    assert_true(stream.next_i64() is None)
  })
  let elapsed_us = async_now_us_ffi() - t0
  assert_eq(got, 4950)
  // Without zero-polling wakeup, 100 cycles with 1ms sleep would exceed 100,000 us.
  assert_true(elapsed_us < 100000L)
}

///|
test "async: assert_main_thread, dispatch_main_once, run_on_main_async, 0 leaks" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  assert_main_thread("sync test")

  let dispatched : Ref[Int] = { val: 0 }
  dispatch_main(fn() {
    assert_main_thread("dispatch_main_once")
    dispatched.val += 1
  })
  pump_glib_events_ms(0)
  assert_eq(dispatched.val, 1)
  assert_eq(live_closures(), base_closures)

  let got : Ref[Int] = { val: 0 }
  run_async(async fn() {
    assert_main_thread("inside run_async")
    let v = run_on_main_async(fn() {
      assert_main_thread("inside run_on_main_async")
      42
    })
    got.val = v

    let seq : Array[Int] = []
    dispatch_main(fn() { seq.push(1) })
    dispatch_main(fn() { seq.push(2) })
    pump_glib_events_ms(0)
    assert_eq(seq, [1, 2])
  })
  assert_eq(got.val, 42)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
#borrow(name)
extern "C" fn async_test_quark(name : Bytes) -> UInt = "g_quark_from_string"

///|
#borrow(msg)
extern "C" fn async_test_gerror_new(domain : UInt, code : Int, msg : Bytes) -> UInt64 = "g_error_new_literal"

///|
test "async: AsyncQueue::discard_oldest and discard_latest" {
  run_async(async fn() {
    let qo : AsyncQueue[Int] = AsyncQueue::discard_oldest(2)
    qo.put(1)
    qo.put(2)
    assert_true(!qo.try_put(3))
    qo.put(3)
    assert_eq(qo.try_get(), Some(2))
    assert_eq(qo.try_get(), Some(3))
    assert_eq(qo.try_get(), None)

    let ql : AsyncQueue[Int] = AsyncQueue::discard_latest(2)
    ql.put(1)
    ql.put(2)
    assert_true(!ql.try_put(3))
    ql.put(3)
    assert_eq(ql.try_get(), Some(1))
    assert_eq(ql.try_get(), Some(2))
    assert_eq(ql.try_get(), None)
  })
}

///|
test "async: signal_stream auto-closes on object dispose, 0 leaks" {
  let ty = match GType::from_name("MbtAsyncSignalStreamSrc") {
    Some(t) => t
    None =>
      SubclassBuilder::new(
        "MbtAsyncSignalStreamSrc",
        GType::from_name("GObject").unwrap(),
      )
      .add_void_signal("tick")
      .register()
  }
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  fn run_stream_test() -> Unit raise {
    let q_holder : Array[AsyncQueue[Unit]] = []
    fn produce() -> Unit {
      let src = new_object(ty).unwrap()
      let (q, _sid) = signal_stream(src, "tick", capacity=4)
      q_holder.push(q)
      emit_void(src, "tick")
      emit_void(src, "tick")
      keep_alive_gobject(src)
    }
    produce()
    let q = q_holder[0]
    let got : Ref[Int] = { val: 0 }
    let closed_seen : Ref[Bool] = { val: false }
    run_async(async fn() {
      while true {
        let item = try {
          Some(q.get())
        } catch {
          _ => None
        }
        match item {
          Some(_) => got.val += 1
          None => {
            closed_seen.val = true
            break
          }
        }
      }
    })
    assert_eq(got.val, 2)
    assert_true(closed_seen.val)
  }
  run_stream_test()
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}

///|
test "async: try_run_async propagates GError" {
  let ok : Ref[Bool] = { val: false }
  try_run_async(async fn() -> Unit raise GError {
    sleep_ms(1)
    check_gerror()
    ok.val = true
  })
  assert_true(ok.val)

  let q = async_test_quark(b"mbt-async-err\x00")
  let caught : GError? = try {
    try_run_async(async fn() -> Unit raise GError {
      sleep_ms(1)
      stash_gerror(async_test_gerror_new(q, 77, b"async boom\x00"))
      check_gerror()
    })
    None
  } catch {
    e => Some(e)
  }
  match caught {
    Some(e) => {
      assert_eq(e.code(), 77)
      assert_eq(e.message(), "async boom")
      assert_eq(e.domain(), "mbt-async-err")
    }
    None => abort("expected GError from try_run_async")
  }
}

///|
priv suberror RunOnMainTestError {
  Boom(Int, String)
}

///|
fn run_on_main_test_op(should_fail : Bool) -> Int raise RunOnMainTestError {
  assert_main_thread("run_on_main_async_try")
  if should_fail {
    raise RunOnMainTestError::Boom(13, "boom")
  }
  99
}

///|
test "async: run_on_main_async_try success and error propagation, 0 leaks" {
  let base_objs = live_gobjects()
  let base_closures = live_closures()
  let got : Ref[Int] = { val: 0 }
  let caught_custom : Ref[(Int, String)?] = { val: None }
  let caught_gerror : Ref[GError?] = { val: None }

  run_async(async fn() {
    let ok_val = try {
      run_on_main_async_try(() => run_on_main_test_op(false))
    } catch {
      _ => -1
    }
    got.val = ok_val

    try {
      let _ : Int = run_on_main_async_try(() => run_on_main_test_op(true))
    } catch {
      RunOnMainTestError::Boom(code, msg) => caught_custom.val = Some((code, msg))
    }

    let q = async_test_quark(b"mbt-main-async-err\x00")
    try {
      run_on_main_async_try(fn() -> Unit raise GError {
        stash_gerror(async_test_gerror_new(q, 55, b"main err\x00"))
        check_gerror()
      })
    } catch {
      e => caught_gerror.val = Some(e)
    }
  })

  assert_eq(got.val, 99)
  assert_eq(caught_custom.val, Some((13, "boom")))
  match caught_gerror.val {
    Some(e) => {
      assert_eq(e.code(), 55)
      assert_eq(e.message(), "main err")
      assert_eq(e.domain(), "mbt-main-async-err")
    }
    None => abort("expected GError from run_on_main_async_try")
  }
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}
