use std::ffi::{CString, c_char};
use std::{ptr, slice};
use tinyasr::{DEFAULT_BEAM, Models, Transcription};

const LANGUAGE: &str = "fr";

#[unsafe(no_mangle)]
pub extern "C" fn sol_tiny_load() -> *mut Models {
    match Models::load_file("fr-de.tzf", "silero_vad.onnx") {
        Ok(models) if models.langs().contains(&LANGUAGE) => Box::into_raw(Box::new(models)),
        Ok(_) => {
            eprintln!("tinyASR: modèle sans la langue française");
            ptr::null_mut()
        }
        Err(reason) => {
            eprintln!("tinyASR: {reason}");
            ptr::null_mut()
        }
    }
}

// The C worker owns one model pointer and releases it after its UDP loop exits.
#[unsafe(no_mangle)]
unsafe extern "C" fn sol_tiny_free(models: *mut Models) {
    if !models.is_null() {
        drop(unsafe { Box::from_raw(models) });
    }
}

// The C worker keeps its initialized mono PCM buffer alive during this call.
#[unsafe(no_mangle)]
unsafe extern "C" fn sol_tiny_recognize(
    models: *const Models,
    pcm: *const f32,
    count: usize,
) -> *mut c_char {
    if models.is_null() || pcm.is_null() || count == 0 {
        return ptr::null_mut();
    }
    let models = unsafe { &*models };
    let pcm = unsafe { slice::from_raw_parts(pcm, count) };
    let mut text = transcribe(models, pcm, DEFAULT_BEAM);
    if text.is_empty() {
        text = transcribe(models, pcm, 1);
    }
    if text.is_empty() {
        text = models.sol_decode_utterance(pcm, LANGUAGE).unwrap_or_default();
    }
    CString::new(text).map_or(ptr::null_mut(), CString::into_raw)
}

fn transcribe(models: &Models, pcm: &[f32], beam: usize) -> String {
    let Ok(mut transcription) = Transcription::new(models, LANGUAGE, beam) else {
        return String::new();
    };
    transcription.push(pcm);
    transcription.finish();

    let mut text = String::new();
    for word in transcription.flatten() {
        if !text.is_empty() && !word.join {
            text.push(' ');
        }
        text.push_str(&word.text);
    }
    text
}

#[unsafe(no_mangle)]
unsafe extern "C" fn sol_tiny_free_text(text: *mut c_char) {
    if !text.is_null() {
        drop(unsafe { CString::from_raw(text) });
    }
}
