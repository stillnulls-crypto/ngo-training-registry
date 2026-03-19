;; NGO Training Attendance Registry
;; A comprehensive system for recording and verifying participant attendance in capacity-building workshops

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-program-full (err u105))
(define-constant err-already-enrolled (err u106))
(define-constant err-not-enrolled (err u107))
(define-constant err-insufficient-attendance (err u108))
(define-constant err-already-checked-in (err u109))
(define-constant err-not-checked-in (err u110))
(define-constant err-certificate-exists (err u111))
(define-constant err-inactive-program (err u112))

;; Data Variables
(define-data-var program-counter uint u0)
(define-data-var participant-counter uint u0)
(define-data-var session-counter uint u0)
(define-data-var attendance-counter uint u0)
(define-data-var certificate-counter uint u0)
(define-data-var organization-name (string-ascii 100) "")
(define-data-var minimum-attendance-percentage uint u75)

;; Data Maps

;; Training Programs
(define-map programs
  { program-id: uint }
  {
    name: (string-ascii 100),
    category: (string-ascii 50),
    facilitator: principal,
    start-date: uint,
    end-date: uint,
    total-sessions: uint,
    duration-hours: uint,
    max-participants: uint,
    enrolled-count: uint,
    completion-threshold: uint,
    status: (string-ascii 20),
    coordinator: principal,
    created-at: uint,
    location: (string-ascii 100)
  }
)

;; Participants
(define-map participants
  { participant-id: uint }
  {
    wallet: principal,
    full-name: (string-ascii 100),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    organization: (string-ascii 100),
    registered-at: uint,
    total-trainings: uint,
    total-certificates: uint,
    skill-level: (string-ascii 20),
    active: bool
  }
)

;; Participant lookup by wallet
(define-map participant-wallets
  { wallet: principal }
  { participant-id: uint }
)

;; Program Enrollments
(define-map enrollments
  { program-id: uint, participant-id: uint }
  {
    enrolled-at: uint,
    status: (string-ascii 20),
    completion-percentage: uint,
    total-hours-attended: uint,
    sessions-attended: uint
  }
)

;; Training Sessions
(define-map sessions
  { session-id: uint }
  {
    program-id: uint,
    session-number: uint,
    date: uint,
    start-time: uint,
    end-time: uint,
    duration-hours: uint,
    facilitator: principal,
    topic: (string-ascii 100),
    attendance-count: uint,
    status: (string-ascii 20)
  }
)

;; Attendance Records
(define-map attendance-records
  { attendance-id: uint }
  {
    session-id: uint,
    program-id: uint,
    participant-id: uint,
    check-in-time: uint,
    check-out-time: uint,
    duration-minutes: uint,
    verified-by: principal,
    notes: (string-ascii 200),
    status: (string-ascii 20)
  }
)

;; Session attendance tracking
(define-map session-attendance
  { session-id: uint, participant-id: uint }
  {
    attendance-id: uint,
    checked-in: bool,
    checked-out: bool
  }
)

;; Certificates
(define-map certificates
  { certificate-id: uint }
  {
    program-id: uint,
    participant-id: uint,
    issued-date: uint,
    serial-number: (string-ascii 50),
    completion-percentage: uint,
    total-hours: uint,
    issued-by: principal,
    verification-hash: (string-ascii 64),
    status: (string-ascii 20)
  }
)

;; Certificate lookup
(define-map participant-certificates
  { program-id: uint, participant-id: uint }
  { certificate-id: uint }
)

;; Coordinators
(define-map program-coordinators
  { coordinator: principal }
  { authorized: bool, programs-managed: uint }
)

;; Facilitators
(define-map facilitators
  { facilitator: principal }
  { authorized: bool, sessions-conducted: uint }
)

;; Private Functions

(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-coordinator (coordinator principal))
  (default-to false (get authorized (map-get? program-coordinators { coordinator: coordinator })))
)

(define-private (is-facilitator (facilitator principal))
  (default-to false (get authorized (map-get? facilitators { facilitator: facilitator })))
)

;; Read Only Functions

(define-read-only (get-program (program-id uint))
  (map-get? programs { program-id: program-id })
)

(define-read-only (get-participant (participant-id uint))
  (map-get? participants { participant-id: participant-id })
)

(define-read-only (get-participant-by-wallet (wallet principal))
  (match (map-get? participant-wallets { wallet: wallet })
    entry (map-get? participants { participant-id: (get participant-id entry) })
    none
  )
)

(define-read-only (get-enrollment (program-id uint) (participant-id uint))
  (map-get? enrollments { program-id: program-id, participant-id: participant-id })
)

(define-read-only (get-session (session-id uint))
  (map-get? sessions { session-id: session-id })
)

(define-read-only (get-attendance-record (attendance-id uint))
  (map-get? attendance-records { attendance-id: attendance-id })
)

(define-read-only (get-certificate (certificate-id uint))
  (map-get? certificates { certificate-id: certificate-id })
)

(define-read-only (get-participant-certificate (program-id uint) (participant-id uint))
  (match (map-get? participant-certificates { program-id: program-id, participant-id: participant-id })
    entry (map-get? certificates { certificate-id: (get certificate-id entry) })
    none
  )
)

(define-read-only (get-session-attendance (session-id uint) (participant-id uint))
  (map-get? session-attendance { session-id: session-id, participant-id: participant-id })
)

(define-read-only (get-organization-name)
  (var-get organization-name)
)

(define-read-only (get-minimum-attendance-percentage)
  (var-get minimum-attendance-percentage)
)

(define-read-only (get-program-count)
  (var-get program-counter)
)

(define-read-only (get-participant-count)
  (var-get participant-counter)
)

(define-read-only (get-session-count)
  (var-get session-counter)
)

(define-read-only (get-attendance-count)
  (var-get attendance-counter)
)

(define-read-only (get-certificate-count)
  (var-get certificate-counter)
)

;; Public Functions

;; Initialize organization
(define-public (initialize-organization (name (string-ascii 100)))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set organization-name name)
    (ok true)
  )
)

;; Set minimum attendance percentage
(define-public (set-minimum-attendance (percentage uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (<= percentage u100) err-invalid-input)
    (var-set minimum-attendance-percentage percentage)
    (ok true)
  )
)

;; Authorize coordinator
(define-public (authorize-coordinator (coordinator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set program-coordinators
      { coordinator: coordinator }
      { authorized: true, programs-managed: u0 }
    ))
  )
)

;; Authorize facilitator
(define-public (authorize-facilitator (facilitator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set facilitators
      { facilitator: facilitator }
      { authorized: true, sessions-conducted: u0 }
    ))
  )
)

;; Register training program
(define-public (register-program
  (name (string-ascii 100))
  (category (string-ascii 50))
  (facilitator principal)
  (start-date uint)
  (end-date uint)
  (total-sessions uint)
  (duration-hours uint)
  (max-participants uint)
  (completion-threshold uint)
  (location (string-ascii 100))
)
  (let
    (
      (program-id (+ (var-get program-counter) u1))
    )
    (asserts! (or (is-contract-owner) (is-coordinator tx-sender)) err-unauthorized)
    (asserts! (> total-sessions u0) err-invalid-input)
    (asserts! (<= completion-threshold u100) err-invalid-input)
    (map-set programs
      { program-id: program-id }
      {
        name: name,
        category: category,
        facilitator: facilitator,
        start-date: start-date,
        end-date: end-date,
        total-sessions: total-sessions,
        duration-hours: duration-hours,
        max-participants: max-participants,
        enrolled-count: u0,
        completion-threshold: completion-threshold,
        status: "active",
        coordinator: tx-sender,
        created-at: stacks-block-height,
        location: location
      }
    )
    (var-set program-counter program-id)
    (ok program-id)
  )
)

;; Update program status
(define-public (update-program-status (program-id uint) (new-status (string-ascii 20)))
  (let
    (
      (program (unwrap! (map-get? programs { program-id: program-id }) err-not-found))
    )
    (asserts! (or (is-contract-owner) (is-eq tx-sender (get coordinator program))) err-unauthorized)
    (ok (map-set programs
      { program-id: program-id }
      (merge program { status: new-status })
    ))
  )
)

;; Register participant
(define-public (register-participant
  (wallet principal)
  (full-name (string-ascii 100))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (organization (string-ascii 100))
  (skill-level (string-ascii 20))
)
  (let
    (
      (participant-id (+ (var-get participant-counter) u1))
    )
    (asserts! (is-none (map-get? participant-wallets { wallet: wallet })) err-already-exists)
    (map-set participants
      { participant-id: participant-id }
      {
        wallet: wallet,
        full-name: full-name,
        email: email,
        phone: phone,
        organization: organization,
        registered-at: stacks-block-height,
        total-trainings: u0,
        total-certificates: u0,
        skill-level: skill-level,
        active: true
      }
    )
    (map-set participant-wallets
      { wallet: wallet }
      { participant-id: participant-id }
    )
    (var-set participant-counter participant-id)
    (ok participant-id)
  )
)

;; Enroll participant in program
(define-public (enroll-participant (program-id uint) (participant-id uint))
  (let
    (
      (program (unwrap! (map-get? programs { program-id: program-id }) err-not-found))
      (participant (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
    )
    (asserts! (is-eq (get status program) "active") err-inactive-program)
    (asserts! (< (get enrolled-count program) (get max-participants program)) err-program-full)
    (asserts! (is-none (map-get? enrollments { program-id: program-id, participant-id: participant-id })) err-already-enrolled)
    (map-set enrollments
      { program-id: program-id, participant-id: participant-id }
      {
        enrolled-at: stacks-block-height,
        status: "enrolled",
        completion-percentage: u0,
        total-hours-attended: u0,
        sessions-attended: u0
      }
    )
    (map-set programs
      { program-id: program-id }
      (merge program { enrolled-count: (+ (get enrolled-count program) u1) })
    )
    (map-set participants
      { participant-id: participant-id }
      (merge participant { total-trainings: (+ (get total-trainings participant) u1) })
    )
    (ok true)
  )
)

;; Create training session
(define-public (create-session
  (program-id uint)
  (session-number uint)
  (date uint)
  (start-time uint)
  (end-time uint)
  (duration-hours uint)
  (facilitator principal)
  (topic (string-ascii 100))
)
  (let
    (
      (session-id (+ (var-get session-counter) u1))
      (program (unwrap! (map-get? programs { program-id: program-id }) err-not-found))
    )
    (asserts! (or (is-contract-owner) (is-coordinator tx-sender)) err-unauthorized)
    (map-set sessions
      { session-id: session-id }
      {
        program-id: program-id,
        session-number: session-number,
        date: date,
        start-time: start-time,
        end-time: end-time,
        duration-hours: duration-hours,
        facilitator: facilitator,
        topic: topic,
        attendance-count: u0,
        status: "scheduled"
      }
    )
    (var-set session-counter session-id)
    (ok session-id)
  )
)

;; Check in participant
(define-public (check-in-participant (session-id uint) (participant-id uint))
  (let
    (
      (session (unwrap! (map-get? sessions { session-id: session-id }) err-not-found))
      (program-id (get program-id session))
      (enrollment (unwrap! (map-get? enrollments { program-id: program-id, participant-id: participant-id }) err-not-enrolled))
      (attendance-id (+ (var-get attendance-counter) u1))
    )
    (asserts! (or (is-facilitator tx-sender) (is-coordinator tx-sender)) err-unauthorized)
    (asserts! (is-none (map-get? session-attendance { session-id: session-id, participant-id: participant-id })) err-already-checked-in)
    (map-set attendance-records
      { attendance-id: attendance-id }
      {
        session-id: session-id,
        program-id: program-id,
        participant-id: participant-id,
        check-in-time: stacks-block-height,
        check-out-time: u0,
        duration-minutes: u0,
        verified-by: tx-sender,
        notes: "",
        status: "checked-in"
      }
    )
    (map-set session-attendance
      { session-id: session-id, participant-id: participant-id }
      {
        attendance-id: attendance-id,
        checked-in: true,
        checked-out: false
      }
    )
    (var-set attendance-counter attendance-id)
    (ok attendance-id)
  )
)

;; Check out participant
(define-public (check-out-participant (session-id uint) (participant-id uint) (duration-minutes uint))
  (let
    (
      (session-att (unwrap! (map-get? session-attendance { session-id: session-id, participant-id: participant-id }) err-not-checked-in))
      (attendance-id (get attendance-id session-att))
      (attendance (unwrap! (map-get? attendance-records { attendance-id: attendance-id }) err-not-found))
      (session (unwrap! (map-get? sessions { session-id: session-id }) err-not-found))
      (program-id (get program-id session))
      (enrollment (unwrap! (map-get? enrollments { program-id: program-id, participant-id: participant-id }) err-not-enrolled))
      (duration-hours (/ duration-minutes u60))
    )
    (asserts! (or (is-facilitator tx-sender) (is-coordinator tx-sender)) err-unauthorized)
    (asserts! (get checked-in session-att) err-not-checked-in)
    (asserts! (not (get checked-out session-att)) err-not-checked-in)
    (map-set attendance-records
      { attendance-id: attendance-id }
      (merge attendance {
        check-out-time: stacks-block-height,
        duration-minutes: duration-minutes,
        status: "completed"
      })
    )
    (map-set session-attendance
      { session-id: session-id, participant-id: participant-id }
      (merge session-att { checked-out: true })
    )
    (map-set enrollments
      { program-id: program-id, participant-id: participant-id }
      (merge enrollment {
        total-hours-attended: (+ (get total-hours-attended enrollment) duration-hours),
        sessions-attended: (+ (get sessions-attended enrollment) u1)
      })
    )
    (map-set sessions
      { session-id: session-id }
      (merge session { attendance-count: (+ (get attendance-count session) u1) })
    )
    (ok true)
  )
)

;; Issue certificate
(define-public (issue-certificate
  (program-id uint)
  (participant-id uint)
  (serial-number (string-ascii 50))
  (verification-hash (string-ascii 64))
)
  (let
    (
      (program (unwrap! (map-get? programs { program-id: program-id }) err-not-found))
      (participant (unwrap! (map-get? participants { participant-id: participant-id }) err-not-found))
      (enrollment (unwrap! (map-get? enrollments { program-id: program-id, participant-id: participant-id }) err-not-enrolled))
      (certificate-id (+ (var-get certificate-counter) u1))
      (completion-pct (/ (* (get sessions-attended enrollment) u100) (get total-sessions program)))
    )
    (asserts! (or (is-contract-owner) (is-coordinator tx-sender)) err-unauthorized)
    (asserts! (is-none (map-get? participant-certificates { program-id: program-id, participant-id: participant-id })) err-certificate-exists)
    (asserts! (>= completion-pct (get completion-threshold program)) err-insufficient-attendance)
    (map-set certificates
      { certificate-id: certificate-id }
      {
        program-id: program-id,
        participant-id: participant-id,
        issued-date: stacks-block-height,
        serial-number: serial-number,
        completion-percentage: completion-pct,
        total-hours: (get total-hours-attended enrollment),
        issued-by: tx-sender,
        verification-hash: verification-hash,
        status: "valid"
      }
    )
    (map-set participant-certificates
      { program-id: program-id, participant-id: participant-id }
      { certificate-id: certificate-id }
    )
    (map-set enrollments
      { program-id: program-id, participant-id: participant-id }
      (merge enrollment {
        status: "completed",
        completion-percentage: completion-pct
      })
    )
    (map-set participants
      { participant-id: participant-id }
      (merge participant { total-certificates: (+ (get total-certificates participant) u1) })
    )
    (var-set certificate-counter certificate-id)
    (ok certificate-id)
  )
)

;; title: training-attendance-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

