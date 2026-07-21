package com.example.coffre_api.dto;

public record SecurityPrefsDto(
        boolean antiCapture,
        boolean antiCopie,
        boolean filigraneActif,
        boolean telechargementAutorise
) {
}
