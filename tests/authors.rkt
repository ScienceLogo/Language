#lang racket/base

(require rackunit racket/file racket/list racket/path racket/port
         "../private/reader.rkt" "../workflow-model.rkt" "../assessor.rkt")

(define (with-source body use)
  (define path (make-temporary-file "sciencelogo-author-~a.rkt"))
  (dynamic-wind
    (lambda () (display-to-file (string-append "#lang sciencelogo\n" body) path #:exists 'truncate))
    (lambda () (use path))
    (lambda () (delete-file path))))

(define (reject pattern body)
  (with-source body
    (lambda (path)
      (check-exn pattern (lambda () (parse-sciencelogo-file path)) body))))

(module+ test
  (define method
    (string-append
     "workflow \"Timing\"\nabout \"A timing plan.\"\n"
     "author [name = \"Zoë Lee\" set orcid to \"0000-0000-0000-0001\"\n"
     "        affiliation = \"Example Lab\" contribution = \"Wrote the \\\"timing\\\" plan.\"]\n"
     "  author [set name to \"Ari Li\"]\n"
     "print \"Ready\"\n"))
  (with-source method
    (lambda (path)
      (define model (read-workflow-model path))
      (check-equal? (workflow-model-title model) "Timing")
      (check-equal? (description-model-text (workflow-model-description model)) "A timing plan.")
      (define authors (workflow-model-authors model))
      (check-equal? (map author-model-name authors) '("Zoë Lee" "Ari Li"))
      (check-equal? (map author-model-orcid authors) '("0000-0000-0000-0001" #f))
      (check-equal? (map author-model-affiliation authors) '("Example Lab" #f))
      (check-equal? (map author-model-contribution authors) '("Wrote the \"timing\" plan." #f))
      (define where (author-model-source (second authors)))
      (check-equal? (source-ref-source where) (path->string path))
      (check-equal? (source-ref-line where) 6)
      (check-equal? (source-ref-column where) 2)
      (check-equal? (workflow-model-performers model) '())
      (check-equal? (map activity-model-kind (workflow-model-activities model)) '(print))
      (check-equal? (workflow-model-items model) '())
      (check-equal? (assessment-checks (assess-file path)) '())
      (check-equal? (with-output-to-string (lambda () (dynamic-require path #f))) "Ready\n")))

  ;; A shared display name does not merge two credits.
  (with-source "author [name = \"Lee\" affiliation = \"Lab A\"] author [name = \"Lee\" affiliation = \"Lab B\"]"
    (lambda (path)
      (check-equal? (map author-model-affiliation (workflow-model-authors (read-workflow-model path)))
                    '("Lab A" "Lab B"))))

  ;; Contributions are text, even when they resemble commands.
  (with-source "author [contribution = \"do review\" name = \"Lee\"]\nto review []\nmust do review\n"
    (lambda (path)
      (check-equal? (map condition-check-outcome (assessment-checks (assess-file path)))
                    '(violated))))
  (reject #rx"unknown result Lee" "author [name = \"Lee\"] print Lee")

  ;; Existing uses of author as a name or record field remain valid.
  (with-source "author = \"Lee\" paper = [author = author] print paper.author"
    (lambda (path)
      (check-equal? (workflow-model-authors (read-workflow-model path)) '())
      (check-equal? (with-output-to-string (lambda () (dynamic-require path #f))) "Lee\n")))

  (reject #rx"author needs a name" "author []")
  (reject #rx"author needs a name" "author [affiliation = \"Lab\"]")
  (reject #rx"duplicate field name" "author [name = \"A\" name = \"B\"]")
  (reject #rx"unknown author field role" "author [name = \"A\" role = \"B\"]")
  (for ([fields '("name = \"  \"" "name = 4" "name = \"A\" orcid = unknown"
                  "name = \"A\" affiliation = lab" "name = \"A\" contribution = [\"B\"]")])
    (reject #rx"nonblank quoted text" (format "author [~a]" fields)))
  (for ([body '("print 1 author [name = \"A\"]"
                "import \"file:///unused\" at \"v1\" as lib author [name = \"A\"]"
                "library lib [author [name = \"A\"]]"
                "to write [author [name = \"A\"]]"
                "do [author [name = \"A\"]]"
                "stage Check from state [] author [name = \"A\"] end stage with state []")])
    (reject #rx"author belongs in the entry workflow header" body))
  (with-source "author [name = \"A\"]"
    (lambda (fragment)
      (reject #rx"author belongs in the entry workflow header"
              (format "include ~s" (path->string (file-name-from-path fragment)))))))
