# frozen_string_literal: true

# Конфигурация бота
TOKEN = '8216714790:AAEQBT_6JdOeV5IQs2JFJqQ5KyDH7zrIanY'

# Загрузка данных меню из файлов
MENU_DATA = MenuLoader.load_menu_data.freeze

class FoodBot
  def initialize
    @token = TOKEN
  end

  def start
    Telegram::Bot::Client.new(@token).run do |bot|
      bot.listen do |message|
        case message
        when Telegram::Bot::Types::Message
          handle_message(bot, message)
        when Telegram::Bot::Types::CallbackQuery
          handle_callback_query(bot, message)
        end
      end
    end
  rescue StandardError => e
    puts "Ошибка: #{e.message}"
    puts e.backtrace
  end

  private

  def handle_message(bot, message)
    # Отправляем приветствие для любого сообщения
    send_welcome_message(bot, message.chat.id)
  end

  def handle_callback_query(bot, callback_query)
    # Сразу отвечаем на callback query чтобы избежать timeout
    begin
      bot.api.answer_callback_query(callback_query_id: callback_query.id)
    rescue StandardError => e
      puts "Не удалось ответить на callback query: #{e.message}"
    end

    chat_id = callback_query.from.id
    data = callback_query.data
    message_id = callback_query.message&.message_id

    return unless message_id # Защита от пустого message_id

    begin
      case data
      when 'main_menu'
        send_restaurants_menu(bot, chat_id, message_id)
      when /^restaurant_info_(.+)$/
        handle_restaurant_info(bot, chat_id, ::Regexp.last_match(1), message_id)
      when /^restaurant_(.+)$/
        handle_restaurant_selection(bot, chat_id, ::Regexp.last_match(1), message_id)
      when /^category_(.+)_(\d+)$/
        restaurant_name = ::Regexp.last_match(1)
        category_index = ::Regexp.last_match(2).to_i
        categories = MENU_DATA[restaurant_name]&.keys
        category_name = categories&.[](category_index)
        if category_name
          handle_category_selection(bot, chat_id, restaurant_name, category_name, message_id)
        end
      when /^dish_(.+)_(\d+)_(\d+)$/
        restaurant_name = ::Regexp.last_match(1)
        category_index = ::Regexp.last_match(2).to_i
        dish_index = ::Regexp.last_match(3).to_i
        categories = MENU_DATA[restaurant_name]&.keys
        category_name = categories&.[](category_index)
        if category_name
          handle_dish_selection(bot, chat_id, restaurant_name, category_name, dish_index, message_id)
        end
      when /^back_to_categories_(.+)$/
        restaurant_name = ::Regexp.last_match(1)
        handle_restaurant_selection(bot, chat_id, restaurant_name, message_id)
      when /^back_to_dishes_(.+)_(\d+)$/
        restaurant_name = ::Regexp.last_match(1)
        category_index = ::Regexp.last_match(2).to_i
        categories = MENU_DATA[restaurant_name]&.keys
        category_name = categories&.[](category_index)
        if category_name
          handle_category_selection(bot, chat_id, restaurant_name, category_name, message_id)
        end
      end
    rescue StandardError => e
      puts "Ошибка обработки callback: #{e.message}"
      # Отправляем приветственное сообщение как fallback
      send_welcome_message(bot, chat_id)
    end
  end

  def handle_restaurant_selection(bot, chat_id, restaurant_name, message_id)
    return unless MENU_DATA.key?(restaurant_name)

    send_categories_menu(bot, chat_id, restaurant_name, message_id)
  end

  def handle_category_selection(bot, chat_id, restaurant_name, category_name, message_id)
    return unless MENU_DATA.dig(restaurant_name, category_name)

    send_dishes_menu(bot, chat_id, restaurant_name, category_name, message_id)
  end

  def handle_dish_selection(bot, chat_id, restaurant_name, category_name, dish_index, message_id)
    dishes = MENU_DATA.dig(restaurant_name, category_name)
    return unless dishes && dishes[dish_index]

    send_dish_details(bot, chat_id, restaurant_name, category_name, dish_index, message_id)
  end

  def handle_restaurant_info(bot, chat_id, restaurant_name, message_id)
    return unless MENU_DATA.key?(restaurant_name)

    send_restaurant_info(bot, chat_id, restaurant_name, message_id)
  end

  def send_welcome_message(bot, chat_id)
    text = "🍽️ Добро пожаловать в каталог блюд!\n\nВыберите заведение:"
    keyboard = create_restaurants_keyboard

    begin
      bot.api.send_message(
        chat_id: chat_id,
        text: text,
        reply_markup: keyboard
      )
    rescue StandardError => e
      puts "Ошибка отправки приветственного сообщения: #{e.message}"
    end
  end

  def send_restaurant_info(bot, chat_id, restaurant_name, message_id = nil)
    text = get_restaurant_info(restaurant_name)
    keyboard = create_restaurant_info_keyboard(restaurant_name)

    if message_id
      # Пытаемся отредактировать, если не получается - удаляем и отправляем новое
      begin
        bot.api.edit_message_text(
          chat_id: chat_id,
          message_id: message_id,
          text: text,
          reply_markup: keyboard,
          parse_mode: 'Markdown'
        )
      rescue StandardError
        # Если не можем отредактировать (например, это было фото), удаляем и отправляем новое
        delete_message_safely(bot, chat_id, message_id)
        begin
          bot.api.send_message(
            chat_id: chat_id,
            text: text,
            reply_markup: keyboard,
            parse_mode: 'Markdown'
          )
        rescue StandardError => e
          puts "Ошибка отправки сообщения: #{e.message}"
        end
      end
    else
      begin
        bot.api.send_message(
          chat_id: chat_id,
          text: text,
          reply_markup: keyboard,
          parse_mode: 'Markdown'
        )
      rescue StandardError => e
        puts "Ошибка отправки информации о заведении: #{e.message}"
      end
    end
  end

  def send_restaurants_menu(bot, chat_id, message_id = nil)
    text = '🍽️ Выберите заведение:'
    keyboard = create_restaurants_keyboard

    if message_id
      # Пытаемся отредактировать, если не получается - удаляем и отправляем новое
      begin
        bot.api.edit_message_text(
          chat_id: chat_id,
          message_id: message_id,
          text: text,
          reply_markup: keyboard
        )
      rescue StandardError
        # Если не можем отредактировать (например, это было фото), удаляем и отправляем новое
        delete_message_safely(bot, chat_id, message_id)
        begin
          bot.api.send_message(
            chat_id: chat_id,
            text: text,
            reply_markup: keyboard
          )
        rescue StandardError => e
          puts "Ошибка отправки сообщения: #{e.message}"
        end
      end
    else
      bot.api.send_message(
        chat_id: chat_id,
        text: text,
        reply_markup: keyboard
      )
    end
  end

  def send_categories_menu(bot, chat_id, restaurant_name, message_id = nil)
    # Добавляем информацию о заведении
    restaurant_info = get_restaurant_info(restaurant_name)
    text = "#{restaurant_info}\n\nВыберите категорию:"
    keyboard = create_categories_keyboard(restaurant_name)

    if message_id
      # Пытаемся отредактировать, если не получается - удаляем и отправляем новое
      begin
        bot.api.edit_message_text(
          chat_id: chat_id,
          message_id: message_id,
          text: text,
          reply_markup: keyboard
        )
      rescue StandardError
        # Если не можем отредактировать (например, это было фото), удаляем и отправляем новое
        delete_message_safely(bot, chat_id, message_id)
        begin
          bot.api.send_message(
            chat_id: chat_id,
            text: text,
            reply_markup: keyboard
          )
        rescue StandardError => e
          puts "Ошибка отправки сообщения: #{e.message}"
        end
      end
    else
      bot.api.send_message(
        chat_id: chat_id,
        text: text,
        reply_markup: keyboard
      )
    end
  end

  def send_dishes_menu(bot, chat_id, restaurant_name, category_name, message_id = nil)
    text = "#{restaurant_name} → #{category_name}\n\nВыберите блюдо:"
    keyboard = create_dishes_keyboard(restaurant_name, category_name)

    if message_id
      # Пытаемся отредактировать, если не получается - удаляем и отправляем новое
      begin
        bot.api.edit_message_text(
          chat_id: chat_id,
          message_id: message_id,
          text: text,
          reply_markup: keyboard
        )
      rescue StandardError
        # Если не можем отредактировать (например, это было фото), удаляем и отправляем новое
        delete_message_safely(bot, chat_id, message_id)
        begin
          bot.api.send_message(
            chat_id: chat_id,
            text: text,
            reply_markup: keyboard
          )
        rescue StandardError => e
          puts "Ошибка отправки сообщения: #{e.message}"
        end
      end
    else
      bot.api.send_message(
        chat_id: chat_id,
        text: text,
        reply_markup: keyboard
      )
    end
  end

  def send_dish_details(bot, chat_id, restaurant_name, category_name, dish_index, message_id = nil)
    dish = MENU_DATA[restaurant_name][category_name][dish_index]

    caption = "🍽️ #{dish['name']}\n\n#{dish['description']}\n\n#{restaurant_name} → #{category_name}"
    keyboard = create_dish_details_keyboard(restaurant_name, category_name)

    # Удаляем предыдущее сообщение если есть
    delete_message_safely(bot, chat_id, message_id) if message_id

    # Отправляем фото с описанием
    begin
      bot.api.send_photo(
        chat_id: chat_id,
        photo: dish['photo'],
        caption: caption,
        reply_markup: keyboard
      )
    rescue StandardError => e
      puts "Ошибка отправки фото: #{e.message}"
      # Fallback: отправляем текстовое сообщение если фото не удалось
      begin
        bot.api.send_message(
          chat_id: chat_id,
          text: caption,
          reply_markup: keyboard
        )
      rescue StandardError => e2
        puts "Критическая ошибка отправки сообщения: #{e2.message}"
      end
    end
  end

  def delete_message_safely(bot, chat_id, message_id)
    return unless message_id
    return if message_id.to_s.empty?

    begin
      bot.api.delete_message(chat_id: chat_id, message_id: message_id)
    rescue StandardError => e
      # Игнорируем определенные ошибки которые не критичны
      error_message = e.message.to_s.downcase
      unless error_message.include?('message to delete not found') ||
        error_message.include?('message can\'t be deleted') ||
        error_message.include?('message is too old')
        puts "Неожиданная ошибка при удалении сообщения #{message_id}: #{e.message}"
      end
    end
  end

  def get_restaurant_info(restaurant_name)
    case restaurant_name
    when 'NewBar'
      "🍺 NewBar\n" \
        "📍 ул. Ленина, 62а\n" \
        "📞 42-83-83\n" \
        "🕐 Пн-Чт: 11:00-01:00, Пт: 11:00-04:00\n    " \
        'Сб: 12:00-04:00, Вс: 12:00-01:00'
    when 'Bird'
      "🦆 Bird (Паназиатская кухня)\n" \
        "📍 Пушкинская, 173а, 7 этаж\n" \
        "📞 +7 (3412) 56-64-46\n" \
        '🕐 Пн-Чт: 11:00-00:00, Пт-Вс: 11:00-02:00'
    else
      restaurant_name.to_s
    end
  end

  def create_restaurants_keyboard
    buttons = MENU_DATA.keys.map do |restaurant_name|
      # Добавляем эмодзи в зависимости от заведения
      case restaurant_name
      when 'NewBar'
      when 'Bird'
      end
      emoji = ''

      Telegram::Bot::Types::InlineKeyboardButton.new(
        text: "#{emoji} #{restaurant_name}",
        callback_data: "restaurant_#{restaurant_name}"
      )
    end

    Telegram::Bot::Types::InlineKeyboardMarkup.new(
      inline_keyboard: buttons.map { |btn| [btn] }
    )
  end

  def create_categories_keyboard(restaurant_name)
    categories = MENU_DATA[restaurant_name].keys
    buttons = categories.each_with_index.map do |category_name, index|
      Telegram::Bot::Types::InlineKeyboardButton.new(
        text: "📋 #{category_name}",
        callback_data: "category_#{restaurant_name}_#{index}"
      )
    end

    # Добавляем кнопку "Информация о заведении"
    # info_button = Telegram::Bot::Types::InlineKeyboardButton.new(
    #   text: 'ℹ️ О заведении',
    #   callback_data: "restaurant_info_#{restaurant_name}"
    # )

    # Добавляем кнопку "Назад"
    back_button = Telegram::Bot::Types::InlineKeyboardButton.new(
      text: '⬅️ Назад к заведениям',
      callback_data: 'main_menu'
    )

    keyboard_rows = buttons.map { |btn| [btn] }
    # keyboard_rows << [info_button]
    keyboard_rows << [back_button]

    Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: keyboard_rows)
  end

  def create_dishes_keyboard(restaurant_name, category_name)
    dishes = MENU_DATA[restaurant_name][category_name]
    categories = MENU_DATA[restaurant_name].keys
    category_index = categories.index(category_name)

    buttons = dishes.each_with_index.map do |dish, index|
      Telegram::Bot::Types::InlineKeyboardButton.new(
        text: "🍽️ #{dish['name']}",
        callback_data: "dish_#{restaurant_name}_#{category_index}_#{index}"
      )
    end

    # Добавляем кнопку "Назад"
    back_button = Telegram::Bot::Types::InlineKeyboardButton.new(
      text: '⬅️ Назад к категориям',
      callback_data: "restaurant_#{restaurant_name}"
    )

    keyboard_rows = buttons.map { |btn| [btn] }
    keyboard_rows << [back_button]

    Telegram::Bot::Types::InlineKeyboardMarkup.new(inline_keyboard: keyboard_rows)
  end

  def create_dish_details_keyboard(restaurant_name, category_name)
    categories = MENU_DATA[restaurant_name].keys
    category_index = categories.index(category_name)
    
    back_button = Telegram::Bot::Types::InlineKeyboardButton.new(
      text: '⬅️ Назад к блюдам',
      callback_data: "back_to_dishes_#{restaurant_name}_#{category_index}"
    )

    menu_button = Telegram::Bot::Types::InlineKeyboardButton.new(
      text: '🏠 Главное меню',
      callback_data: 'main_menu'
    )

    Telegram::Bot::Types::InlineKeyboardMarkup.new(
      inline_keyboard: [[back_button], [menu_button]]
    )
  end

  def create_restaurant_info_keyboard(restaurant_name)
    back_button = Telegram::Bot::Types::InlineKeyboardButton.new(
      text: '⬅️ Назад к категориям',
      callback_data: "restaurant_#{restaurant_name}"
    )

    menu_button = Telegram::Bot::Types::InlineKeyboardButton.new(
      text: '🏠 Главное меню',
      callback_data: 'main_menu'
    )

    Telegram::Bot::Types::InlineKeyboardMarkup.new(
      inline_keyboard: [[back_button], [menu_button]]
    )
  end
end