const form = document.querySelector('#create')
const message = document.querySelector('#message')
const users = document.querySelector('#users')
const events = document.querySelector('#events')

async function request(path, method = 'GET', data) {
  const response = await fetch('/admin/' + path, {
    method,
    headers: {'Content-Type': 'application/json', 'X-SKUD-Admin': '1'},
    body: JSON.stringify(data)
  })
  const result = await response.json()
  if (!response.ok) throw new Error(result.error || 'Ошибка запроса')
  return result
}

function row(table, cells) {
  const tr = table.insertRow()
  for (const cell of cells) tr.insertCell().textContent = cell
  return tr
}

async function refresh() {
  const list = await request('users')
  const history = await request('events')
  users.replaceChildren()
  events.replaceChildren()
  message.textContent = list.length ? 'Записей в базе — ' + list.length : 'Пока нет сотрудников. Добавь первую запись.'
  for (const user of list) {
    const status = user.active ? 'Активен' : 'Заблокирован'
    const tr = row(users, [user.id, user.number, user.name, status])
    tr.cells[3].className = user.active ? 'active' : 'blocked'
    const button = document.createElement('button')
    button.className = 'light'
    button.textContent = user.active ? 'Заблокировать' : 'Активировать'
    button.onclick = async () => {
      button.disabled = true
      try {
        await request('users/' + user.id, 'PATCH', {active: !user.active})
        await refresh()
      } catch (error) {
        message.textContent = error.message
        button.disabled = false
      }
    }
    const phone = document.createElement('button')
    phone.className = 'light'
    phone.textContent = 'Привязать телефон'
    phone.onclick = async () => {
      const code = prompt('Код с телефона для ' + user.name + '. Прежняя привязка будет заменена.')
      if (!code) return
      try {
        await request('users/' + user.id + '/phone', 'POST', {code: code.replace(/\s/g, '')})
        await refresh()
        message.textContent = 'Телефон привязан к записи ' + user.number
      } catch (error) {
        message.textContent = error.message
      }
    }
    tr.insertCell().append(button, ' ', phone)
  }
  const actions = {link: 'Привязка телефона', create: 'Создание', block: 'Блокировка', enable: 'Активация'}
  for (const event of history) {
    row(events, [new Date(event.time).toLocaleString('ru-RU'), event.user_id, actions[event.action], event.admin])
  }
}

form.onsubmit = async event => {
  event.preventDefault()
  const button = form.querySelector('button')
  button.disabled = true
  try {
    const data = Object.fromEntries(new FormData(form))
    await request('users', 'POST', data)
    form.reset()
    await refresh()
    message.textContent = data.name + (data.code ? ' — сотрудник добавлен, телефон привязан' : ' — сотрудник добавлен')
  } catch (error) {
    message.textContent = error.message
  } finally {
    button.disabled = false
  }
}

function load() {
  refresh().catch(error => {message.textContent = error.message})
}

document.querySelector('#refresh').onclick = load
load()
