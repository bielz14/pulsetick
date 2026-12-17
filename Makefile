up:
	docker compose up -d --build
down:
	docker compose down
logs:
	docker compose logs -f
load-test:
	k6 run load-tests/booking-spike.js
