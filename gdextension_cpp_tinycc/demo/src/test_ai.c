// example test_ai.c for gdtinycc https://github.com/system-er/gdtinycc/tree/main
// chat with a local llama-server-ai on port 8080
// download ai for example qwen2.5-0.5b-instruct-q4_k_m.gguf
// before start llama-server with the model:
// llama-server.exe -m qwen2.5-0.5b-instruct-q4_k_m.gguf --port 8080

#include <stddef.h>
#include <stdio.h>
#include <string.h>

#include "gdtinycc_runtime.h"

static void *http_node = NULL;
static void *chat_display = NULL;
static void *input_field = NULL;
static void *send_button = NULL;

static GDExtensionVariant request_args[4];
static GDExtensionVariant empty_headers;

static char conversation[4096];
static int conversation_len = 0;

static void append_to_conversation(const char *role, const char *content) {
	char entry[1024];
	snprintf(entry, sizeof(entry), "%s: %s\n\n", role, content);

	int entry_len = (int)strlen(entry);
	if (conversation_len + entry_len < (int)sizeof(conversation) - 1) {
		memcpy(conversation + conversation_len, entry, entry_len);
		conversation_len += entry_len;
		conversation[conversation_len] = '\0';
	}

	if (chat_display) {
		GDExtensionVariant text_var;
		memset(&text_var, 0, sizeof(text_var));
		text_var.type = VARTYPE_STRING;
		snprintf(text_var.value.s, sizeof(text_var.value.s), "%s", conversation);
		godot_set_variant(chat_display, "text", text_var);
	}
}

static void clear_input() {
	if (input_field) {
		GDExtensionVariant empty;
		memset(&empty, 0, sizeof(empty));
		empty.type = VARTYPE_STRING;
		empty.value.s[0] = '\0';
		godot_set_variant(input_field, "text", empty);
	}
}

static void send_message(const char *user_text) {
	if (!user_text || user_text[0] == '\0') {
		godot_print("empty message");
		return;
	}

	godot_print("send message: %s", user_text);

	append_to_conversation("You", user_text);
	clear_input();

	char json_body[512];
	snprintf(json_body, sizeof(json_body),
        "{"
        "\"model\": \"local\","
        "\"messages\": ["
            "{\"role\": \"user\", \"content\": \"%s\"}"
        "],"
        "\"max_tokens\": 256,"
        "\"temperature\": 0.7"
		"}",
		user_text
	);

	memset(request_args, 0, sizeof(request_args));

	request_args[0].type = VARTYPE_STRING;
	snprintf(request_args[0].value.s, sizeof(request_args[0].value.s),
		"http://127.0.0.1:8080/v1/chat/completions");

	request_args[1] = empty_headers;

	request_args[2].type = VARTYPE_INT;
	request_args[2].value.i = 2;

	request_args[3].type = VARTYPE_STRING;
	snprintf(request_args[3].value.s, sizeof(request_args[3].value.s), "%s", json_body);

	godot_call_deferred(http_node, "request", 4, request_args);
}

static void on_request_completed(
	void *user_data,
	int arg_count,
	GDExtensionVariant *args
) {
	(void)user_data;

	if (!args || arg_count < 4) {
		godot_print("Invalid callback arguments");
		return;
	}

	godot_print("HTTP Status: %d", args[1].value.i);

	if (args[3].type == 29 && args[3].ptr) {
		GDExtensionVariant size_var;
		memset(&size_var, 0, sizeof(size_var));
		godot_call_pod(args[3].ptr, 29, "size", 0, NULL, &size_var);

		int body_size = size_var.value.i;

		if (body_size > 0) {
			char body_str[2048];
			int max_len = (body_size < 2047) ? body_size : 2047;

			GDExtensionVariant get_arg, byte_var;

			for (int i = 0; i < max_len; i++) {
				memset(&get_arg, 0, sizeof(get_arg));
				memset(&byte_var, 0, sizeof(byte_var));

				get_arg.type = VARTYPE_INT;
				get_arg.value.i = i;

				godot_call_pod(args[3].ptr, 29, "get", 1, &get_arg, &byte_var);
				body_str[i] = (char)byte_var.value.i;
			}
			body_str[max_len] = '\0';

			char *content_start = strstr(body_str, "\"content\":\"");
			if (content_start) {
				content_start += 11;

				char *content_end = strchr(content_start, '"');
				if (content_end) {
					*content_end = '\0';
					append_to_conversation("AI", content_start);
					godot_print("AI-answer: %s", content_start);
				} else {
					append_to_conversation("AI", "(answer not parsed)");
				}
			} else {
				append_to_conversation("AI (raw)", body_str);
			}
		}
	}
}

static void on_send_pressed(void *user_data, GDExtensionVariant arg) {
	(void)user_data;
	(void)arg;

	if (!input_field) return;

	GDExtensionVariant text_var;
	memset(&text_var, 0, sizeof(text_var));
	godot_get_variant(input_field, "text", &text_var);

	if (text_var.type == VARTYPE_STRING) {
		send_message(text_var.value.s);
	}
}

void _ready(void *self) {
	godot_print("LLAMA CHAT START");

	void *parent = godot_get_node(self, "/root/Main");
	if (!parent) {
		godot_print("ERROR: Main not found");
		return;
	}

	void *headers_array = godot_create("PackedStringArray");
	if (headers_array) {
		memset(&empty_headers, 0, sizeof(empty_headers));
		empty_headers.type = 30;
		empty_headers.ptr = headers_array;
	}

	chat_display = godot_create("TextEdit");
	if (chat_display) {
		godot_add_child_deferred(parent, chat_display);

		GDExtensionVariant v;

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_VECTOR2;
		v.value.vec2.x = 20;
		v.value.vec2.y = 20;
		godot_set_variant(chat_display, "position", v);

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_VECTOR2;
		v.value.vec2.x = 760;
		v.value.vec2.y = 450;
		godot_set_variant(chat_display, "size", v);

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_BOOL;
		v.value.b = 1;
		godot_set_variant(chat_display, "editable", v);
	}

	input_field = godot_create("LineEdit");
	if (input_field) {
		godot_add_child_deferred(parent, input_field);

		GDExtensionVariant v;

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_VECTOR2;
		v.value.vec2.x = 20;
		v.value.vec2.y = 490;
		godot_set_variant(input_field, "position", v);

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_VECTOR2;
		v.value.vec2.x = 600;
		v.value.vec2.y = 40;
		godot_set_variant(input_field, "size", v);

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_STRING;
		snprintf(v.value.s, sizeof(v.value.s), "input...");
		godot_set_variant(input_field, "placeholder_text", v);
	}

	send_button = godot_create("Button");
	if (send_button) {
		godot_add_child_deferred(parent, send_button);

		GDExtensionVariant v;

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_VECTOR2;
		v.value.vec2.x = 640;
		v.value.vec2.y = 490;
		godot_set_variant(send_button, "position", v);

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_VECTOR2;
		v.value.vec2.x = 140;
		v.value.vec2.y = 40;
		godot_set_variant(send_button, "size", v);

		memset(&v, 0, sizeof(v));
		v.type = VARTYPE_STRING;
		snprintf(v.value.s, sizeof(v.value.s), "Send");
		godot_set_variant(send_button, "text", v);

		godot_connect(self, send_button, "pressed", on_send_pressed, NULL);
	}

	http_node = godot_create("HTTPRequest");
	if (http_node) {
		godot_add_child_deferred(parent, http_node);
		godot_connect(self, http_node, "request_completed", on_request_completed, NULL);
	}

	conversation[0] = '\0';
	conversation_len = 0;

	append_to_conversation("System","before start llama-server with the model:");
	append_to_conversation("System","llama-server.exe -m qwen2.5-0.5b-instruct-q4_k_m.gguf --port 8080");
	append_to_conversation("System", "Chat ready.");

	godot_print("Chat UI ready");
}

void main(void) {
}
