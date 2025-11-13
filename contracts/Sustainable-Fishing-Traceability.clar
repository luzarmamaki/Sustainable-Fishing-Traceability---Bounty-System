(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-sensor (err u102))
(define-constant err-already-verified (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-catch (err u105))

(define-constant achievement-bronze u1)
(define-constant achievement-silver u2)
(define-constant achievement-gold u3)
(define-constant achievement-platinum u4)

(define-constant grade-a-plus u95)
(define-constant grade-a u85)
(define-constant grade-b u75)
(define-constant grade-c u65)
(define-constant grade-d u50)

(define-constant multiplier-a-plus u140)
(define-constant multiplier-a u125)
(define-constant multiplier-b u110)
(define-constant multiplier-c u100)
(define-constant multiplier-d u90)

(define-data-var current-season uint u1)
(define-data-var season-duration uint u4320)

(define-map catches 
  {catch-id: uint} 
  {
    fisher: principal,
    species: (string-ascii 50),
    weight: uint,
    location: (string-ascii 100),
    timestamp: uint,
    verified: bool,
    sustainable: bool,
    bounty-claimed: bool
  })

(define-map sensors 
  {sensor-id: principal} 
  {
    active: bool,
    reputation: uint,
    total-verifications: uint
  })

(define-map fisher-stats 
  {fisher: principal} 
  {
    total-catches: uint,
    sustainable-catches: uint,
    total-bounty: uint
  })

(define-data-var next-catch-id uint u1)
(define-data-var bounty-pool uint u0)
(define-data-var bounty-per-kg uint u100)

(define-public (register-sensor (sensor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set sensors {sensor-id: sensor} {active: true, reputation: u100, total-verifications: u0})
    (ok true)))

(define-public (deactivate-sensor (sensor principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? sensors {sensor-id: sensor})
      sensor-data (begin
        (map-set sensors {sensor-id: sensor} (merge sensor-data {active: false}))
        (ok true))
      err-not-found)))

(define-public (register-catch (species (string-ascii 50)) (weight uint) (location (string-ascii 100)))
  (let ((catch-id (var-get next-catch-id)))
    (map-set catches 
      {catch-id: catch-id}
      {
        fisher: tx-sender,
        species: species,
        weight: weight,
        location: location,
        timestamp: stacks-block-height,
        verified: false,
        sustainable: false,
        bounty-claimed: false
      })
    (match (map-get? fisher-stats {fisher: tx-sender})
      stats (map-set fisher-stats {fisher: tx-sender} (merge stats {total-catches: (+ (get total-catches stats) u1)}))
      (map-set fisher-stats {fisher: tx-sender} {total-catches: u1, sustainable-catches: u0, total-bounty: u0}))
    (var-set next-catch-id (+ catch-id u1))
    (ok catch-id)))

(define-public (verify-catch (catch-id uint) (is-sustainable bool))
  (let ((sensor-data (unwrap! (map-get? sensors {sensor-id: tx-sender}) err-invalid-sensor)))
    (asserts! (get active sensor-data) err-invalid-sensor)
    (match (map-get? catches {catch-id: catch-id})
      catch-data 
      (begin
        (asserts! (not (get verified catch-data)) err-already-verified)
        (map-set catches {catch-id: catch-id} (merge catch-data {verified: true, sustainable: is-sustainable}))
        (map-set sensors {sensor-id: tx-sender} 
          (merge sensor-data {
            total-verifications: (+ (get total-verifications sensor-data) u1),
            reputation: (if is-sustainable (+ (get reputation sensor-data) u1) (get reputation sensor-data))
          }))
        (ok true))
      err-not-found)))

(define-public (claim-bounty (catch-id uint))
  (match (map-get? catches {catch-id: catch-id})
    catch-data
    (begin
      (asserts! (is-eq (get fisher catch-data) tx-sender) err-owner-only)
      (asserts! (get verified catch-data) err-not-found)
      (asserts! (get sustainable catch-data) err-invalid-catch)
      (asserts! (not (get bounty-claimed catch-data)) err-already-verified)
      (let ((bounty-amount (* (get weight catch-data) (var-get bounty-per-kg))))
        (asserts! (>= (var-get bounty-pool) bounty-amount) err-insufficient-funds)
        (try! (stx-transfer? bounty-amount (as-contract tx-sender) tx-sender))
        (var-set bounty-pool (- (var-get bounty-pool) bounty-amount))
        (map-set catches {catch-id: catch-id} (merge catch-data {bounty-claimed: true}))
        (match (map-get? fisher-stats {fisher: tx-sender})
          stats (map-set fisher-stats {fisher: tx-sender} 
            (merge stats {
              sustainable-catches: (+ (get sustainable-catches stats) u1),
              total-bounty: (+ (get total-bounty stats) bounty-amount)
            }))
          (map-set fisher-stats {fisher: tx-sender} 
            {total-catches: u1, sustainable-catches: u1, total-bounty: bounty-amount}))
        (ok bounty-amount)))
    err-not-found))

(define-public (fund-bounty-pool)
  (let ((amount (stx-get-balance tx-sender)))
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set bounty-pool (+ (var-get bounty-pool) amount))
    (ok amount)))

(define-public (set-bounty-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set bounty-per-kg new-rate)
    (ok true)))

(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get bounty-pool)) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set bounty-pool (- (var-get bounty-pool) amount))
    (ok amount)))

(define-read-only (get-catch (catch-id uint))
  (map-get? catches {catch-id: catch-id}))

(define-read-only (get-sensor (sensor principal))
  (map-get? sensors {sensor-id: sensor}))

(define-read-only (get-fisher-stats (fisher principal))
  (map-get? fisher-stats {fisher: fisher}))

(define-read-only (get-bounty-pool)
  (var-get bounty-pool))

(define-read-only (get-bounty-rate)
  (var-get bounty-per-kg))

(define-read-only (get-next-catch-id)
  (var-get next-catch-id))

(define-read-only (calculate-bounty (weight uint))
  (* weight (var-get bounty-per-kg)))

(define-read-only (is-catch-sustainable (catch-id uint))
  (match (map-get? catches {catch-id: catch-id})
    catch-data (and (get verified catch-data) (get sustainable catch-data))
    false))

(define-read-only (get-fisher-sustainability-rate (fisher principal))
  (match (map-get? fisher-stats {fisher: fisher})
    stats 
    (if (> (get total-catches stats) u0)
      (/ (* (get sustainable-catches stats) u100) (get total-catches stats))
      u0)
    u0))


(define-map leaderboard
  {season: uint, fisher: principal}
  {
    score: uint,
    rank: uint,
    achievement-level: uint,
    bounty-multiplier: uint
  })

(define-map season-metadata
  {season: uint}
  {
    start-block: uint,
    end-block: uint,
    total-participants: uint,
    is-active: bool
  })

(define-map fisher-achievements
  {fisher: principal}
  {
    total-score: uint,
    best-achievement: uint,
    seasons-participated: uint,
    total-ranks-earned: uint
  })

(define-public (start-new-season)
  (let 
    (
      (season (var-get current-season))
      (start stacks-block-height)
      (end (+ start (var-get season-duration)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set season-metadata {season: season} 
      {start-block: start, end-block: end, total-participants: u0, is-active: true})
    (var-set current-season (+ season u1))
    (ok season)))

(define-public (update-fisher-score (fisher principal) (score uint))
  (let 
    (
      (season (var-get current-season))
      (achievement (calculate-achievement score))
      (multiplier (get-multiplier achievement))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set leaderboard {season: season, fisher: fisher}
      {score: score, rank: u0, achievement-level: achievement, bounty-multiplier: multiplier})
    (match (map-get? fisher-achievements {fisher: fisher})
      data (map-set fisher-achievements {fisher: fisher}
        (merge data {
          total-score: (+ (get total-score data) score),
          best-achievement: (if (> achievement (get best-achievement data)) achievement (get best-achievement data)),
          seasons-participated: (+ (get seasons-participated data) u1)
        }))
      (map-set fisher-achievements {fisher: fisher}
        {total-score: score, best-achievement: achievement, seasons-participated: u1, total-ranks-earned: u0}))
    (ok true)))

(define-private (calculate-achievement (score uint))
  (if (>= score u1000) achievement-platinum
    (if (>= score u500) achievement-gold
      (if (>= score u250) achievement-silver
        achievement-bronze))))

(define-private (get-multiplier (achievement uint))
  (if (is-eq achievement achievement-platinum) u150
    (if (is-eq achievement achievement-gold) u125
      (if (is-eq achievement achievement-silver) u110
        u100))))

(define-read-only (get-fisher-leaderboard (season uint) (fisher principal))
  (map-get? leaderboard {season: season, fisher: fisher}))

(define-read-only (get-fisher-achievements (fisher principal))
  (map-get? fisher-achievements {fisher: fisher}))

(define-read-only (get-current-season)
  (var-get current-season))

(define-read-only (get-season-info (season uint))
  (map-get? season-metadata {season: season}))

(define-read-only (get-bounty-multiplier (fisher principal))
  (match (map-get? leaderboard {season: (var-get current-season), fisher: fisher})
    data (get bounty-multiplier data)
    u100))


(define-map catch-quality
  {catch-id: uint}
  {
    grade-score: uint,
    grade-letter: (string-ascii 2),
    quality-multiplier: uint,
    graded-by: principal,
    grade-timestamp: uint
  })

(define-private (calculate-quality-score (weight uint) (block-delay uint) (sensor-rep uint))
  (let
    (
      (size-score (if (>= weight u50) u40 (if (>= weight u25) u30 (if (>= weight u10) u20 u10))))
      (freshness-score (if (<= block-delay u10) u40 (if (<= block-delay u50) u25 (if (<= block-delay u100) u15 u5))))
      (reputation-score (/ sensor-rep u5))
    )
    (+ size-score (+ freshness-score reputation-score))))

(define-private (get-grade-letter (score uint))
  (if (>= score grade-a-plus) "A+"
    (if (>= score grade-a) "A"
      (if (>= score grade-b) "B"
        (if (>= score grade-c) "C" "D")))))

(define-private (get-quality-multiplier (score uint))
  (if (>= score grade-a-plus) multiplier-a-plus
    (if (>= score grade-a) multiplier-a
      (if (>= score grade-b) multiplier-b
        (if (>= score grade-c) multiplier-c multiplier-d)))))

(define-public (grade-catch (catch-id uint))
  (let
    (
      (catch-data (unwrap! (map-get? catches {catch-id: catch-id}) err-not-found))
      (sensor-data (unwrap! (map-get? sensors {sensor-id: tx-sender}) err-invalid-sensor))
    )
    (asserts! (get active sensor-data) err-invalid-sensor)
    (asserts! (get verified catch-data) err-not-found)
    (let
      (
        (block-delay (- stacks-block-height (get timestamp catch-data)))
        (quality-score (calculate-quality-score (get weight catch-data) block-delay (get reputation sensor-data)))
        (grade-letter (get-grade-letter quality-score))
        (quality-mult (get-quality-multiplier quality-score))
      )
      (map-set catch-quality {catch-id: catch-id}
        {grade-score: quality-score, grade-letter: grade-letter, quality-multiplier: quality-mult, 
         graded-by: tx-sender, grade-timestamp: stacks-block-height})
      (ok {score: quality-score, grade: grade-letter, multiplier: quality-mult}))))

(define-read-only (get-catch-quality (catch-id uint))
  (map-get? catch-quality {catch-id: catch-id}))

(define-read-only (calculate-premium-bounty (catch-id uint))
  (match (map-get? catch-quality {catch-id: catch-id})
    quality-data
      (match (map-get? catches {catch-id: catch-id})
        catch-data (* (* (get weight catch-data) (var-get bounty-per-kg)) (/ (get quality-multiplier quality-data) u100))
        u0)
    u0))
