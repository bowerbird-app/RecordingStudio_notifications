import { Controller } from "@hotwired/stimulus"

const BADGE_CLASS = "absolute -right-1 -top-1 inline-flex h-5 min-w-5 items-center justify-center rounded-[var(--badge-radius)] bg-[var(--color-danger-background-color)] px-1 text-xs font-semibold leading-none text-[var(--color-danger-text-color)] ring-2 ring-[var(--surface-background-color)]"

export default class extends Controller {
  static targets = ["content", "loading", "error"]
  static values = {
    url: String,
    interval: Number,
    limit: Number,
    countKnown: Boolean,
    count: Number,
    overflow: String,
    rootId: String
  }

  connect() {
    this.menuCount = null
    this.countEtag = null
    this.bindBell()
    if (!this.countKnownValue) this.refreshCount()
    this.startPolling()
  }

  disconnect() {
    this.stopPolling()
    this.unbindBell()
    this.restorePopover()
  }

  bindBell() {
    this.unbindBell()
    const button = this.bellButton
    if (!button) return

    this.onBellClick = () => this.handleBellClick()
    this.boundButton = button
    button.addEventListener("click", this.onBellClick, true)
  }

  unbindBell() {
    if (!this.boundButton || !this.onBellClick) return

    this.boundButton.removeEventListener("click", this.onBellClick, true)
    this.boundButton = null
  }

  handleBellClick() {
    this.parkPopover()
    const button = this.bellButton
    if (!button) return

    window.setTimeout(() => {
      if (!button.isConnected) return
      if (button.getAttribute("aria-expanded") !== "true") return
      if (!this.menuStale()) return

      this.showLoading()
      this.loadMenu()
    }, 0)
  }

  menuStale() {
    if (this.menuCount == null) return true

    return Number(this.countValue) !== this.menuCount
  }

  showLoading() {
    const panel = this.panel
    if (!panel || !this.hasLoadingTarget) return

    panel.innerHTML = this.loadingTarget.innerHTML
  }

  showError() {
    const panel = this.panel
    if (!panel) return

    if (this.hasErrorTarget) {
      panel.innerHTML = this.errorTarget.innerHTML
      return
    }

    panel.textContent = "Couldn't load notifications"
  }

  async loadMenu() {
    if (!this.urlValue || this.menuRequest) return

    let loaded = false
    try {
      this.menuRequest = this.fetchJson(this.buildMenuUrl())
      const payload = await this.menuRequest
      if (!payload || typeof payload.menu_html !== "string") return

      this.applyMenu(payload.menu_html)
      loaded = true
      const unreadCount = Number(payload.unread_count)
      if (Number.isFinite(unreadCount)) {
        this.countValue = unreadCount
        this.menuCount = unreadCount
        this.updateBadge(unreadCount)
      }
    } catch (_error) {
      // The error state replaces the loading skeleton. The next open tries again.
    } finally {
      this.menuRequest = null
      if (!loaded) {
        this.menuCount = null
        this.showError()
      }
    }
  }

  applyMenu(html) {
    const nextPopover = new DOMParser()
      .parseFromString(html, "text/html")
      .querySelector("[data-controller~='flat-pack--popover']")

    if (this.popover && nextPopover) {
      this.popover.innerHTML = nextPopover.innerHTML
      return
    }

    if (!this.hasContentTarget) return

    this.contentTarget.innerHTML = html
    this.bindBell()
  }

  async refreshCount() {
    if (!this.urlValue || this.countRequest) return

    try {
      const headers = {}
      if (this.countEtag) headers["If-None-Match"] = this.countEtag
      this.countRequest = this.fetchJson(this.buildCountUrl(), headers)
      const payload = await this.countRequest
      if (!payload || payload.unchanged) return
      if (payload.etag) this.countEtag = payload.etag

      const unreadCount = Number(payload.unread_count)
      if (!Number.isFinite(unreadCount)) return

      this.countValue = unreadCount
      this.updateBadge(unreadCount)
    } catch (_error) {
      // Ignore a missed count and try again on the next interval.
    } finally {
      this.countRequest = null
    }
  }

  updateBadge(count) {
    const button = this.bellButton
    if (!button) return

    const label = button.querySelector(".sr-only")?.textContent?.trim() || "Notifications"
    const total = Number(count)
    const badge = button.querySelector(":scope > span[aria-hidden='true']")

    if (!Number.isFinite(total) || total <= 0) {
      badge?.remove()
      button.setAttribute("aria-label", label)
      return
    }

    const node = badge || this.createBadge(button)
    node.textContent = total > 9 ? (this.overflowValue || "9+") : String(total)
    button.setAttribute(
      "aria-label",
      total > 9 ? `${label}, 9 or more unread` : `${label}, ${total} unread`
    )
  }

  createBadge(button) {
    const node = document.createElement("span")
    node.setAttribute("aria-hidden", "true")
    node.className = BADGE_CLASS
    button.appendChild(node)
    return node
  }

  startPolling() {
    this.stopPolling()

    const interval = this.normalizedIntervalSeconds()
    this.pollingTimer = window.setInterval(() => {
      this.refreshCount()
    }, interval * 1000)
  }

  stopPolling() {
    if (!this.pollingTimer) return

    window.clearInterval(this.pollingTimer)
    this.pollingTimer = null
  }

  buildMenuUrl() {
    const url = new URL(this.urlValue, window.location.origin)

    if (this.hasLimitValue && this.limitValue > 0) {
      url.searchParams.set("limit", String(this.limitValue))
    }

    return url.toString()
  }

  buildCountUrl() {
    const url = new URL(this.urlValue, window.location.origin)
    url.searchParams.set("count_only", "1")
    if (this.hasRootIdValue && this.rootIdValue) {
      url.searchParams.set("root_recording_id", this.rootIdValue)
    }
    return url.toString()
  }

  async fetchJson(url, headers = {}) {
    const response = await fetch(url, {
      headers: { Accept: "application/json", ...headers },
      credentials: "same-origin",
      cache: "no-store"
    })

    if (response.status === 304) return { unchanged: true }
    if (!response.ok) return null

    const payload = await response.json()
    const etag = response.headers && typeof response.headers.get === "function" ? response.headers.get("ETag") : null
    if (etag && payload && typeof payload === "object") payload.etag = etag
    return payload
  }

  normalizedIntervalSeconds() {
    const interval = this.intervalValue
    return Number.isFinite(interval) && interval > 0 ? interval : 60
  }

  parkPopover() {
    const popover = this.popover
    if (!popover || popover.parentElement === document.body) {
      this.portaledPopover = popover
      return
    }

    this.popoverHome = popover.parentElement
    this.popoverNext = popover.nextSibling
    document.body.appendChild(popover)
    this.portaledPopover = popover
  }

  restorePopover() {
    const popover = this.portaledPopover
    if (!popover) return

    const home = this.popoverHome
    if (home?.isConnected) {
      const next = this.popoverNext
      if (next?.parentElement === home) home.insertBefore(popover, next)
      else home.appendChild(popover)
    } else if (popover.parentElement === document.body) {
      popover.remove()
    }

    this.portaledPopover = null
  }

  get bellButton() {
    if (!this.hasContentTarget) return null

    return this.contentTarget.querySelector("button[aria-haspopup='dialog']")
  }

  get popover() {
    if (this.portaledPopover?.isConnected) return this.portaledPopover
    if (!this.hasContentTarget) return null

    return this.contentTarget.querySelector("[data-controller~='flat-pack--popover']")
  }

  get panel() {
    return this.popover?.querySelector(":scope > div") || null
  }
}
