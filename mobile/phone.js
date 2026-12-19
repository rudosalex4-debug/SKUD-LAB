const label = document.querySelector('#label')
const title = document.querySelector('#title')
const caption = document.querySelector('#caption')
const value = document.querySelector('#value')
const statusLine = document.querySelector('#status')
const hint = document.querySelector('#hint')
const time = document.querySelector('#time')
const button = document.querySelector('#refresh')
let timer

function show(data) {
  statusLine.hidden = !!data.code
  value.className = data.code ? 'code' : ''
  if (data.code) {
    label.textContent = 'Регистрация'
    title.textContent = 'Привязка телефона'
    caption.textContent = 'Код для администратора'
    value.textContent = data.code.slice(0, 4) + ' ' + data.code.slice(4)
    hint.textContent = 'Введи эти 8 цифр в панели на ноутбуке. Код действует 10 минут. Карточка появится автоматически.'
  } else {
    label.textContent = 'Мой профиль'
    title.textContent = data.name
    caption.textContent = 'Табельный номер'
    value.textContent = data.number
    statusLine.textContent = data.active ? '●  Запись активна' : '○  Запись заблокирована'
    hint.textContent = data.active ? 'Ты зарегистрирован в системе.' : 'Обратись к администратору.'
  }
  time.textContent = 'Обновлено в ' + new Date().toLocaleTimeString('ru-RU')
}

async function refresh() {
  if (button.disabled || document.hidden) return
  clearTimeout(timer)
  button.disabled = true
  const controller = new AbortController()
  const timeout = setTimeout(() => controller.abort(), 9000)
  try {
    let response = await fetch('/mobile/me', {signal: controller.signal})
    if (response.status === 401) {
      response = await fetch('/mobile/start', {
        method: 'POST', headers: {'X-SKUD-Phone': '1'}, signal: controller.signal
      })
    }
    if (!response.ok) throw new Error()
    show(await response.json())
  } catch {
    label.textContent = 'Соединение'
    title.textContent = 'Нет связи'
    caption.textContent = 'Статус'
    value.className = ''
    value.textContent = 'Данные недоступны'
    statusLine.hidden = true
    hint.textContent = 'Проверь Wi-Fi и окно запуска на ноутбуке.'
    time.textContent = 'Повторяем запрос…'
  } finally {
    clearTimeout(timeout)
    button.disabled = false
    timer = setTimeout(refresh, 3000)
  }
}

button.onclick = refresh
document.addEventListener('visibilitychange', refresh)
refresh()
