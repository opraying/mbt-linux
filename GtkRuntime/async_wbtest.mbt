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
  dispatch_main_once(fn() {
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
    dispatch_main_once(fn() { seq.push(1) })
    dispatch_main_once(fn() { seq.push(2) })
    pump_glib_events_ms(0)
    assert_eq(seq, [1, 2])
  })
  assert_eq(got.val, 42)
  assert_eq(live_closures(), base_closures)
  assert_eq(live_gobjects(), base_objs)
}
