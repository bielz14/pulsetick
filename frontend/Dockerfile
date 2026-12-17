FROM node:22-alpine
WORKDIR /app

# Dependencies in the image: docker-compose mounts ./frontend over /app and keeps
# /app/node_modules as a volume seeded from here (after adding a dependency, recreate
# it with: docker compose up -d --build -V frontend).
COPY package.json package-lock.json ./
RUN npm ci

COPY . .
EXPOSE 5173
CMD ["npm", "run", "dev", "--", "--host", "0.0.0.0", "--port", "5173"]
