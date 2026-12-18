"""Request limits (throttling) for the sign-in endpoints.

Stops one person or bot from guessing passwords, creating many accounts or
flooding someone's inbox with reset emails. Counts are kept in this server's
memory, which is right for a single API server; with several servers behind a
load balancer, move the counts to a shared store such as Redis.
"""

import math
import threading
import time
from collections import defaultdict, deque

from fastapi import HTTPException, Request, status


class RateLimiter:
    """Sliding-window counter: at most `limit` events per `window` seconds per key."""

    def __init__(self) -> None:
        self._events: dict[str, deque[float]] = defaultdict(deque)
        self._lock = threading.Lock()

    def _trim(self, events: deque[float], window: float, now: float) -> None:
        while events and events[0] <= now - window:
            events.popleft()

    def retry_after(self, key: str, limit: int, window: float) -> int | None:
        """Seconds to wait if `key` is already at its limit, else None. Records nothing."""
        now = time.monotonic()
        with self._lock:
            events = self._events[key]
            self._trim(events, window, now)
            if len(events) < limit:
                return None
            return max(1, math.ceil(events[0] + window - now))

    def record(self, key: str) -> None:
        with self._lock:
            self._events[key].append(time.monotonic())

    def hit(self, key: str, limit: int, window: float) -> int | None:
        """Count one event; return seconds to wait if this goes over the limit."""
        now = time.monotonic()
        with self._lock:
            events = self._events[key]
            self._trim(events, window, now)
            if len(events) >= limit:
                return max(1, math.ceil(events[0] + window - now))
            events.append(now)
            return None

    def clear(self, key: str) -> None:
        with self._lock:
            self._events.pop(key, None)

    def reset(self) -> None:
        with self._lock:
            self._events.clear()


limiter = RateLimiter()


def client_ip(request: Request) -> str:
    # The direct peer only. X-Forwarded-For can be faked by the caller, so it
    # is only trustworthy once a known proxy sets it; add that when deployed.
    return request.client.host if request.client else "unknown"


def too_many(wait_seconds: int) -> HTTPException:
    minutes = max(1, math.ceil(wait_seconds / 60))
    unit = "minute" if minutes == 1 else "minutes"
    return HTTPException(
        status_code=status.HTTP_429_TOO_MANY_REQUESTS,
        detail=f"Too many attempts. Please wait {minutes} {unit} and try again.",
        headers={"Retry-After": str(wait_seconds)},
    )


def enforce(key: str, limit: int, window: float) -> None:
    """Count one request for `key`; raise 429 once it goes over the limit."""
    wait = limiter.hit(key, limit, window)
    if wait is not None:
        raise too_many(wait)
